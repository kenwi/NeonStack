using System.Text.Json;
using Microsoft.Extensions.Logging;
using Tetris.Highscores.Shared;

namespace Tetris.Highscores.Server;

/// <summary>Outcome of a score submission. Rank is 1-based within the mode's leaderboard.</summary>
public sealed record ScoreAddResult(bool Accepted, int Rank, int TotalEntriesForMode, string Error = "")
{
    public static readonly ScoreAddResult Duplicate = new(false, 0, 0, "This score has already been submitted.");

    public static ScoreAddResult Rejected(string error) => new(false, 0, 0, error);

    public bool IsDuplicate =>
        !Accepted && Error.Contains("already been submitted", StringComparison.OrdinalIgnoreCase);
}

public sealed class JsonFileScoreStore
{
    public const int MaxReplayBytes = 1_048_576;
    /// <summary>A score that lands at this rank or better must include a replay.</summary>
    public const int ReplayRequiredRank = 10;
    /// <summary>Upper bound for a single personal-records response.</summary>
    public const int MaxPersonalRecords = 500;

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true
    };

    private readonly string _filePath;
    private readonly string _replayDir;
    private readonly ILogger<JsonFileScoreStore> _logger;
    private readonly SemaphoreSlim _lock = new(1, 1);

    public JsonFileScoreStore(IConfiguration configuration, ILogger<JsonFileScoreStore> logger)
    {
        _filePath = configuration["Highscores:FilePath"] ?? "highscores.json";
        var configuredReplayDir = configuration["Highscores:ReplayDirectory"];
        _replayDir = string.IsNullOrWhiteSpace(configuredReplayDir)
            ? Path.Combine(Path.GetDirectoryName(Path.GetFullPath(_filePath)) ?? ".", "replays")
            : configuredReplayDir;
        _logger = logger;
        _logger.LogInformation(
            "JsonFileScoreStore initialized. FilePath={FilePath}, ReplayDir={ReplayDir}",
            Path.GetFullPath(_filePath),
            Path.GetFullPath(_replayDir));
    }

    public async Task<ScoreAddResult> TryAddScoreAsync(
        ScoreSubmission submission,
        string? replayJson = null,
        CancellationToken cancellationToken = default)
    {
        await _lock.WaitAsync(cancellationToken);
        try
        {
            var checksum = ScoreChecksum.Compute(submission);
            var data = await ReadAsync(cancellationToken);

            if (ContainsChecksum(data, checksum))
            {
                _logger.LogWarning(
                    "Score rejected (duplicate checksum): ModeId={ModeId}, PlayerName={PlayerName}, " +
                    "FinalScore={FinalScore}, Checksum={Checksum}, FilePath={FilePath}",
                    submission.ModeId,
                    submission.PlayerName,
                    submission.FinalScore,
                    checksum,
                    _filePath);
                return ScoreAddResult.Duplicate;
            }

            if (!data.Modes.TryGetValue(submission.ModeId, out var entries))
            {
                entries = [];
                data.Modes[submission.ModeId] = entries;
            }

            var submittedAt = DateTimeOffset.Now;
            var newEntry = new StoredScoreEntry
            {
                PlayerName = submission.PlayerName,
                PlayerId = submission.PlayerId ?? string.Empty,
                FinalScore = submission.FinalScore,
                LinesCleared = submission.LinesCleared,
                Level = submission.Level,
                ElapsedSeconds = submission.ElapsedSeconds,
                SubmittedAt = submittedAt,
                Checksum = checksum,
                HasReplay = false
            };
            var rank = ProjectedRank(entries, newEntry);
            var replayRequired = rank <= ReplayRequiredRank;
            if (replayRequired && string.IsNullOrWhiteSpace(replayJson))
            {
                _logger.LogWarning(
                    "Score rejected (top {RankLimit} requires a replay): ModeId={ModeId}, PlayerName={PlayerName}, " +
                    "FinalScore={FinalScore}, ProjectedRank={Rank}",
                    ReplayRequiredRank,
                    submission.ModeId,
                    submission.PlayerName,
                    submission.FinalScore,
                    rank);
                return ScoreAddResult.Rejected("Top 10 scores require a replay.");
            }

            if (!string.IsNullOrWhiteSpace(replayJson))
            {
                if (!TryPrepareReplay(replayJson, newEntry, out var replayError))
                {
                    _logger.LogWarning(
                        "Score rejected (replay): ModeId={ModeId}, PlayerName={PlayerName}, FinalScore={FinalScore}, Error={Error}",
                        submission.ModeId,
                        submission.PlayerName,
                        submission.FinalScore,
                        replayError);
                    return ScoreAddResult.Rejected(replayError);
                }

                Directory.CreateDirectory(_replayDir);
                var replayPath = ReplayPath(checksum);
                await File.WriteAllTextAsync(replayPath, replayJson, cancellationToken);
                newEntry.HasReplay = true;
                _logger.LogInformation(
                    "Replay attached: Checksum={Checksum}, ModeId={ModeId}, Bytes={Bytes}, Path={Path}",
                    checksum,
                    submission.ModeId,
                    System.Text.Encoding.UTF8.GetByteCount(replayJson),
                    replayPath);
            }

            entries.Add(newEntry);

            _logger.LogInformation(
                "Score persisted: ModeId={ModeId}, PlayerName={PlayerName}, PlayerId={PlayerId}, FinalScore={FinalScore}, " +
                "Rank={Rank}, ModeEntryCount={ModeEntryCount}, FilePath={FilePath}",
                submission.ModeId,
                submission.PlayerName,
                string.IsNullOrEmpty(submission.PlayerId) ? "(none)" : submission.PlayerId,
                submission.FinalScore,
                rank,
                entries.Count,
                _filePath);

            await WriteAsync(data, cancellationToken);
            return new ScoreAddResult(true, rank, entries.Count);
        }
        finally
        {
            _lock.Release();
        }
    }

    public async Task<IReadOnlyList<HighscoreEntry>> GetTopAsync(
        string modeId,
        int top,
        CancellationToken cancellationToken = default)
    {
        await _lock.WaitAsync(cancellationToken);
        try
        {
            var data = await ReadAsync(cancellationToken);
            if (!data.Modes.TryGetValue(modeId, out var entries))
                return Array.Empty<HighscoreEntry>();

            var results = entries
                .OrderByDescending(e => e.FinalScore)
                .ThenBy(e => e.ElapsedSeconds)
                .ThenBy(e => e.SubmittedAt)
                .Take(top)
                .Select((entry, index) => new HighscoreEntry
                {
                    Rank = index + 1,
                    PlayerName = entry.PlayerName,
                    FinalScore = entry.FinalScore,
                    LinesCleared = entry.LinesCleared,
                    Level = entry.Level,
                    ElapsedSeconds = entry.ElapsedSeconds,
                    SubmittedAt = entry.SubmittedAt,
                    Checksum = entry.Checksum,
                    HasReplay = entry.HasReplay
                })
                .ToArray();

            _logger.LogInformation(
                "Leaderboard queried: ModeId={ModeId}, RequestedTop={RequestedTop}, ReturnedCount={ReturnedCount}, " +
                "TotalStoredForMode={TotalStoredForMode}",
                modeId,
                top,
                results.Length,
                entries.Count);

            return results;
        }
        finally
        {
            _lock.Release();
        }
    }

    /// <summary>
    /// Every stored score for a player name, best score first. Matching ignores case,
    /// so the same name on another device is included. Rank is that score's place on its own board.
    /// </summary>
    public async Task<IReadOnlyList<PersonalScoreEntry>> GetForPlayerNameAsync(
        string playerName,
        int top,
        string? modeId = null,
        CancellationToken cancellationToken = default)
    {
        await _lock.WaitAsync(cancellationToken);
        try
        {
            if (string.IsNullOrEmpty(playerName))
                return Array.Empty<PersonalScoreEntry>();

            var data = await ReadAsync(cancellationToken);
            var matches = new List<PersonalScoreEntry>();
            foreach (var (boardId, entries) in data.Modes)
            {
                if (!string.IsNullOrEmpty(modeId) && !string.Equals(boardId, modeId, StringComparison.Ordinal))
                    continue;
                var ordered = entries
                    .OrderByDescending(e => e.FinalScore)
                    .ThenBy(e => e.ElapsedSeconds)
                    .ThenBy(e => e.SubmittedAt)
                    .ToList();
                for (var i = 0; i < ordered.Count; i++)
                {
                    var entry = ordered[i];
                    var storedName = ScoreSanitizer.SanitizePlayerName(entry.PlayerName);
                    if (!string.Equals(storedName, playerName, StringComparison.OrdinalIgnoreCase))
                        continue;
                    matches.Add(ToPersonalEntry(boardId, i + 1, entry));
                }
            }

            var results = matches
                .OrderByDescending(e => e.FinalScore)
                .ThenBy(e => e.ElapsedSeconds)
                .ThenByDescending(e => e.SubmittedAt)
                .Take(top)
                .ToArray();

            _logger.LogInformation(
                "Personal records queried: PlayerName={PlayerName}, ModeId={ModeId}, RequestedTop={RequestedTop}, " +
                "ReturnedCount={ReturnedCount}, MatchedCount={MatchedCount}",
                playerName,
                string.IsNullOrEmpty(modeId) ? "(all)" : modeId,
                top,
                results.Length,
                matches.Count);

            return results;
        }
        finally
        {
            _lock.Release();
        }
    }

    private static PersonalScoreEntry ToPersonalEntry(string modeId, int rank, StoredScoreEntry entry) => new()
    {
        Rank = rank,
        ModeId = modeId,
        PlayerName = entry.PlayerName,
        FinalScore = entry.FinalScore,
        LinesCleared = entry.LinesCleared,
        Level = entry.Level,
        ElapsedSeconds = entry.ElapsedSeconds,
        SubmittedAt = entry.SubmittedAt,
        Checksum = entry.Checksum,
        HasReplay = entry.HasReplay
    };

    public async Task<(bool Ok, string Error)> TryAttachReplayAsync(
        string checksum,
        string modeId,
        string replayJson,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(checksum))
            return (false, "Checksum is required.");
        if (string.IsNullOrWhiteSpace(modeId))
            return (false, "ModeId is required.");
        if (string.IsNullOrWhiteSpace(replayJson))
            return (false, "Replay body is required.");

        if (!TryPrepareReplay(replayJson, null, out var prepareError))
            return (false, prepareError);

        await _lock.WaitAsync(cancellationToken);
        try
        {
            var data = await ReadAsync(cancellationToken);
            if (!data.Modes.TryGetValue(modeId, out var modeEntries))
                return (false, "No score found for checksum.");

            var match = modeEntries.FirstOrDefault(e =>
                !string.IsNullOrEmpty(e.Checksum) &&
                string.Equals(e.Checksum, checksum, StringComparison.OrdinalIgnoreCase));
            if (match == null)
                return (false, "No score found for checksum.");

            if (!TryMatchReplayOutcome(replayJson, match, out var outcomeError))
                return (false, outcomeError);

            var byteCount = System.Text.Encoding.UTF8.GetByteCount(replayJson);
            Directory.CreateDirectory(_replayDir);
            var path = ReplayPath(checksum);
            await File.WriteAllTextAsync(path, replayJson, cancellationToken);
            match.HasReplay = true;
            await WriteAsync(data, cancellationToken);

            _logger.LogInformation(
                "Replay attached: Checksum={Checksum}, ModeId={ModeId}, Bytes={Bytes}, Path={Path}",
                checksum,
                modeId,
                byteCount,
                path);
            return (true, string.Empty);
        }
        finally
        {
            _lock.Release();
        }
    }

    public async Task<string?> GetReplayJsonAsync(string checksum, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(checksum))
            return null;

        await _lock.WaitAsync(cancellationToken);
        try
        {
            var path = ReplayPath(checksum);
            if (!File.Exists(path))
                return null;
            return await File.ReadAllTextAsync(path, cancellationToken);
        }
        finally
        {
            _lock.Release();
        }
    }

    private string ReplayPath(string checksum)
    {
        var safe = new string(checksum.Where(ch => char.IsAsciiLetterOrDigit(ch) || ch is '-' or '_').ToArray());
        if (string.IsNullOrEmpty(safe))
            safe = "invalid";
        return Path.Combine(_replayDir, $"{safe}.json");
    }

    private static bool TryPrepareReplay(string replayJson, StoredScoreEntry? entry, out string error)
    {
        error = string.Empty;
        if (string.IsNullOrWhiteSpace(replayJson))
        {
            error = "Replay body is required.";
            return false;
        }

        var byteCount = System.Text.Encoding.UTF8.GetByteCount(replayJson);
        if (byteCount > MaxReplayBytes)
        {
            error = "Replay exceeds size limit.";
            return false;
        }

        if (!TryValidateReplaySchema(replayJson, out error))
            return false;
        if (entry != null && !TryMatchReplayOutcome(replayJson, entry, out error))
            return false;
        return true;
    }

    /// <summary>
    /// 1-based rank the candidate would take. Higher score wins. Equal score prefers the shorter run,
    /// then the earlier submit.
    /// </summary>
    private static int ProjectedRank(IReadOnlyList<StoredScoreEntry> entries, StoredScoreEntry candidate)
    {
        var rank = 1;
        foreach (var existing in entries)
        {
            if (Beats(existing, candidate))
                rank++;
        }

        return rank;
    }

    private static bool Beats(StoredScoreEntry existing, StoredScoreEntry candidate)
    {
        if (existing.FinalScore != candidate.FinalScore)
            return existing.FinalScore > candidate.FinalScore;
        if (existing.ElapsedSeconds < candidate.ElapsedSeconds)
            return true;
        if (existing.ElapsedSeconds > candidate.ElapsedSeconds)
            return false;
        return existing.SubmittedAt <= candidate.SubmittedAt;
    }

    private static bool TryValidateReplaySchema(string replayJson, out string error)
    {
        error = string.Empty;
        try
        {
            using var doc = JsonDocument.Parse(replayJson);
            var root = doc.RootElement;
            if (root.ValueKind != JsonValueKind.Object)
            {
                error = "Replay must be a JSON object.";
                return false;
            }

            if (!root.TryGetProperty("v", out var version) || !TryReadInt(version, out var versionValue) ||
                versionValue != 1)
            {
                error = "Unsupported replay version.";
                return false;
            }

            // Godot hash() often exceeds Int32; accept full Int64 JSON integers (and float ints).
            if (!root.TryGetProperty("seed", out var seed) || !TryReadInt64(seed, out _))
            {
                error = "Replay seed is required.";
                return false;
            }

            if (!root.TryGetProperty("tickHz", out var tickHz) || !TryReadInt(tickHz, out var tickHzValue) ||
                tickHzValue != 60)
            {
                error = "Replay tickHz must be 60.";
                return false;
            }

            if (!root.TryGetProperty("events", out var events) || events.ValueKind != JsonValueKind.Array)
            {
                error = "Replay events array is required.";
                return false;
            }

            return true;
        }
        catch (JsonException)
        {
            error = "Replay JSON is invalid.";
            return false;
        }
    }

    private static bool TryMatchReplayOutcome(string replayJson, StoredScoreEntry entry, out string error)
    {
        error = string.Empty;
        try
        {
            using var doc = JsonDocument.Parse(replayJson);
            var root = doc.RootElement;
            if (root.TryGetProperty("finalScore", out var score) && TryReadInt(score, out var finalScore) &&
                finalScore != entry.FinalScore)
            {
                error = "Replay finalScore does not match stored score.";
                return false;
            }

            if (root.TryGetProperty("linesCleared", out var lines) && TryReadInt(lines, out var linesCleared) &&
                linesCleared != entry.LinesCleared)
            {
                error = "Replay linesCleared does not match stored score.";
                return false;
            }

            return true;
        }
        catch (JsonException)
        {
            error = "Replay JSON is invalid.";
            return false;
        }
    }

    /// <summary>Godot JSON often emits ints as floats (1.0). Accept both.</summary>
    private static bool TryReadInt(JsonElement element, out int value)
    {
        if (element.TryGetInt32(out value))
            return true;

        if (element.ValueKind == JsonValueKind.Number &&
            element.TryGetDouble(out var number) &&
            double.IsFinite(number) &&
            Math.Abs(number - Math.Truncate(number)) < 0.0000001 &&
            number >= int.MinValue &&
            number <= int.MaxValue)
        {
            value = (int)number;
            return true;
        }

        value = 0;
        return false;
    }

    /// <summary>Same as TryReadInt but for Int64 (Godot hash seeds often exceed Int32.MaxValue).</summary>
    private static bool TryReadInt64(JsonElement element, out long value)
    {
        if (element.TryGetInt64(out value))
            return true;

        if (element.ValueKind == JsonValueKind.Number &&
            element.TryGetDouble(out var number) &&
            double.IsFinite(number) &&
            Math.Abs(number - Math.Truncate(number)) < 0.0000001 &&
            number >= long.MinValue &&
            number <= long.MaxValue)
        {
            value = (long)number;
            return true;
        }

        value = 0;
        return false;
    }

    private static bool ContainsChecksum(HighscoreStoreData data, string checksum) =>
        data.Modes.Values
            .SelectMany(entries => entries)
            .Any(entry => !string.IsNullOrEmpty(entry.Checksum) &&
                          string.Equals(entry.Checksum, checksum, StringComparison.OrdinalIgnoreCase));

    private async Task<HighscoreStoreData> ReadAsync(CancellationToken cancellationToken)
    {
        if (!File.Exists(_filePath))
            return new HighscoreStoreData();

        await using var stream = File.OpenRead(_filePath);
        var data = await JsonSerializer.DeserializeAsync<HighscoreStoreData>(stream, JsonOptions, cancellationToken);
        return data ?? new HighscoreStoreData();
    }

    private async Task WriteAsync(HighscoreStoreData data, CancellationToken cancellationToken)
    {
        var directory = Path.GetDirectoryName(_filePath);
        if (!string.IsNullOrEmpty(directory))
            Directory.CreateDirectory(directory);

        await using var stream = File.Create(_filePath);
        await JsonSerializer.SerializeAsync(stream, data, JsonOptions, cancellationToken);
    }

    private sealed class HighscoreStoreData
    {
        public Dictionary<string, List<StoredScoreEntry>> Modes { get; set; } = new(StringComparer.OrdinalIgnoreCase);
    }

    private sealed class StoredScoreEntry
    {
        public string PlayerName { get; set; } = string.Empty;
        /// <summary>Device player id. Empty on scores stored before personal records.</summary>
        public string PlayerId { get; set; } = string.Empty;
        public int FinalScore { get; set; }
        public int LinesCleared { get; set; }
        public int Level { get; set; }
        public float ElapsedSeconds { get; set; }
        public DateTimeOffset SubmittedAt { get; set; }
        public string Checksum { get; set; } = string.Empty;
        public bool HasReplay { get; set; }
    }
}
