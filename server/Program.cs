using System.Text.Json;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.Extensions.Primitives;
using Tetris.Highscores.Server;
using Tetris.Highscores.Server.Logging;
using Tetris.Highscores.Shared;

var builder = WebApplication.CreateBuilder(args);

builder.Logging.AddFileLogger(builder.Configuration);

const string dataConfigPath = "/data/appsettings.json";
if (File.Exists(dataConfigPath))
    builder.Configuration.AddJsonFile(dataConfigPath, optional: false, reloadOnChange: true);

builder.Services.Configure<ForwardedHeadersOptions>(options =>
{
    options.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
    options.KnownIPNetworks.Clear();
    options.KnownProxies.Clear();
});

builder.Services.AddSingleton<JsonFileScoreStore>();
builder.Services.AddSingleton<ChallengeStore>();
builder.Services.AddSingleton<SubmissionRejectionTracker>();
builder.Services.AddHttpClient<DiscordScoreAnnouncer>();
builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
    {
        var origins = builder.Configuration.GetSection("Cors:Origins").Get<string[]>() ??
        [
            "http://localhost:8060",
            "http://127.0.0.1:8060",
            "http://localhost:8080",
            "http://127.0.0.1:8080"
        ];

        policy.WithOrigins(origins)
            .AllowAnyHeader()
            .AllowAnyMethod();
    });
});

var app = builder.Build();

app.UseForwardedHeaders();
app.UseMiddleware<RequestLoggingMiddleware>();

var startupLogger = app.Services.GetRequiredService<ILoggerFactory>().CreateLogger("Tetris.Highscores.Server");
var scoreFilePath = app.Configuration["Highscores:FilePath"] ?? "highscores.json";
var challengesFilePath = app.Configuration["Highscores:ChallengesFilePath"];
if (string.IsNullOrWhiteSpace(challengesFilePath))
{
    var scoreDir = Path.GetDirectoryName(Path.GetFullPath(scoreFilePath)) ?? ".";
    challengesFilePath = Path.Combine(scoreDir, "challenges.json");
}
var logFilePath = app.Configuration["Logging:File:Path"];
startupLogger.LogInformation(
    "Highscores server starting. ScoreFile={ScoreFile}, ChallengesFile={ChallengesFile}, LogFile={LogFile}, CorsOrigins={CorsOrigins}",
    Path.GetFullPath(scoreFilePath),
    Path.GetFullPath(challengesFilePath),
    string.IsNullOrWhiteSpace(logFilePath) ? "(disabled)" : Path.GetFullPath(logFilePath),
    string.Join(", ", app.Configuration.GetSection("Cors:Origins").Get<string[]>() ?? []));

if (File.Exists(dataConfigPath))
{
    ChangeToken.OnChange(
        () => app.Configuration.GetReloadToken(),
        () => startupLogger.LogInformation("Configuration reloaded from {ConfigPath}", dataConfigPath));
}

if (!app.Environment.IsDevelopment())
    app.UseHttpsRedirection();
app.UseCors();

app.MapPost("/api/challenges", async (
    CreateChallengeRequest request,
    ChallengeStore challenges,
    HttpContext httpContext,
    ILogger<Program> logger,
    CancellationToken cancellationToken) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    logger.LogInformation(
        "POST /api/challenges request: ClientIp={ClientIp}, Name={Name}, Family={Family}, Difficulty={Difficulty}",
        clientIp,
        request.Name,
        request.Family,
        request.Difficulty);

    var (challenge, error) = await challenges.TryCreateAsync(request, cancellationToken);
    if (challenge == null)
    {
        logger.LogWarning(
            "POST /api/challenges rejected: ClientIp={ClientIp}, Error={Error}",
            clientIp,
            error);
        return Results.BadRequest(new { error });
    }

    logger.LogInformation(
        "POST /api/challenges succeeded: ClientIp={ClientIp}, Id={Id}, Family={Family}, Difficulty={Difficulty}",
        clientIp,
        challenge.Id,
        challenge.Family,
        challenge.Difficulty);
    return Results.Ok(challenge);
});

app.MapGet("/api/challenges/{id}", async (
    string id,
    ChallengeStore challenges,
    HttpContext httpContext,
    ILogger<Program> logger,
    CancellationToken cancellationToken) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    logger.LogInformation(
        "GET /api/challenges/{Id} request: ClientIp={ClientIp}, RawId={RawId}",
        id,
        clientIp,
        id);

    var challenge = await challenges.TryGetAsync(id, cancellationToken);
    if (challenge == null)
    {
        logger.LogWarning(
            "GET /api/challenges not found: ClientIp={ClientIp}, RawId={RawId}",
            clientIp,
            id);
        return Results.NotFound(new { error = "Challenge not found." });
    }

    logger.LogInformation(
        "GET /api/challenges/{Id} succeeded: ClientIp={ClientIp}",
        challenge.Id,
        clientIp);
    return Results.Ok(challenge);
});

app.MapPost("/api/sessions", (
    SessionStartRequest request,
    HttpContext httpContext,
    ILogger<Program> logger) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    var origin = httpContext.Request.Headers.Origin.ToString();
    var userAgent = httpContext.Request.Headers.UserAgent.ToString();
    var modeId = ScoreSanitizer.SanitizeModeId(request.ModeId);
    var playerName = ScoreSanitizer.SanitizePlayerName(request.PlayerName);
    var playerId = ScoreSanitizer.SanitizePlayerId(request.PlayerId);

    logger.LogInformation(
        "POST /api/sessions request: ClientIp={ClientIp}, Origin={Origin}, UserAgent={UserAgent}, ModeId={ModeId}",
        clientIp,
        string.IsNullOrEmpty(origin) ? "(none)" : origin,
        string.IsNullOrEmpty(userAgent) ? "(none)" : userAgent,
        string.IsNullOrEmpty(modeId) ? "(none)" : modeId);

    if (string.IsNullOrEmpty(modeId))
    {
        logger.LogWarning(
            "POST /api/sessions rejected: ClientIp={ClientIp}, ModeId={ModeId}, PlayerName={PlayerName}, PlayerId={PlayerId}, Error={Error}",
            clientIp,
            "(none)",
            playerName,
            string.IsNullOrEmpty(playerId) ? "(none)" : playerId,
            "ModeId is required.");
        return Results.BadRequest(new { error = "ModeId is required." });
    }

    logger.LogInformation(
        "POST /api/sessions succeeded: ClientIp={ClientIp}, ModeId={ModeId}, PlayerName={PlayerName}, PlayerId={PlayerId}",
        clientIp,
        modeId,
        playerName,
        string.IsNullOrEmpty(playerId) ? "(none)" : playerId);
    return Results.Ok(new { message = "Session started." });
});

app.MapPost("/api/scores", async (
    ScoreSubmission submission,
    JsonFileScoreStore store,
    ChallengeStore challenges,
    DiscordScoreAnnouncer announcer,
    SubmissionRejectionTracker rejectionTracker,
    HttpContext httpContext,
    ILogger<Program> logger,
    CancellationToken cancellationToken) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    var origin = httpContext.Request.Headers.Origin.ToString();
    var referer = httpContext.Request.Headers.Referer.ToString();
    var userAgent = httpContext.Request.Headers.UserAgent.ToString();

    logger.LogInformation(
        "POST /api/scores request: ClientIp={ClientIp}, Origin={Origin}, Referer={Referer}, UserAgent={UserAgent}",
        clientIp,
        string.IsNullOrEmpty(origin) ? "(none)" : origin,
        string.IsNullOrEmpty(referer) ? "(none)" : referer,
        string.IsNullOrEmpty(userAgent) ? "(none)" : userAgent);

    var levelCap = await ResolveLevelCapAsync(submission.ModeId, challenges, cancellationToken);
    if (!ScoreSubmissionHandler.TryPrepare(submission, logger, levelCap, out var normalized, out var error))
    {
        var isSuspectedFake = error.Contains("Checksum", StringComparison.OrdinalIgnoreCase);
        var rejectionCount = rejectionTracker.RecordRejection(clientIp);
        if (rejectionTracker.IsRepeatOffender(clientIp, rejectionCount))
        {
            logger.LogWarning(
                "Repeat score rejection offender: ClientIp={ClientIp}, RejectionCount={RejectionCount}, " +
                "WindowMinutes={WindowMinutes}, Threshold={Threshold}",
                clientIp,
                rejectionCount,
                rejectionTracker.Window.TotalMinutes,
                rejectionTracker.Threshold);
        }

        logger.LogWarning(
            "POST /api/scores rejected: ClientIp={ClientIp}, Origin={Origin}, UserAgent={UserAgent}, " +
            "ModeId={ModeId}, PlayerName={PlayerName}, FinalScore={FinalScore}, RejectionCount={RejectionCount}, " +
            "SuspectedFake={SuspectedFake}, Error={Error}",
            clientIp,
            string.IsNullOrEmpty(origin) ? "(none)" : origin,
            string.IsNullOrEmpty(userAgent) ? "(none)" : userAgent,
            submission.ModeId,
            submission.PlayerName,
            submission.FinalScore,
            rejectionCount,
            isSuspectedFake,
            error);
        return Results.BadRequest(new { error });
    }

    string? replayJson = null;
    if (submission.Replay.ValueKind == JsonValueKind.Object)
        replayJson = submission.Replay.GetRawText();

    var addResult = await store.TryAddScoreAsync(normalized, replayJson, cancellationToken);
    if (!addResult.Accepted)
    {
        if (addResult.IsDuplicate)
        {
            logger.LogWarning(
                "POST /api/scores rejected (duplicate): ClientIp={ClientIp}, ModeId={ModeId}, PlayerName={PlayerName}, FinalScore={FinalScore}",
                clientIp,
                normalized.ModeId,
                normalized.PlayerName,
                normalized.FinalScore);
            return Results.Conflict(new { error = addResult.Error });
        }

        logger.LogWarning(
            "POST /api/scores rejected: ClientIp={ClientIp}, ModeId={ModeId}, PlayerName={PlayerName}, " +
            "FinalScore={FinalScore}, Error={Error}",
            clientIp,
            normalized.ModeId,
            normalized.PlayerName,
            normalized.FinalScore,
            addResult.Error);
        return Results.BadRequest(new { error = addResult.Error });
    }

    announcer.AnnounceInBackground(normalized, addResult);

    if (!string.IsNullOrEmpty(normalized.PlayerId))
    {
        try
        {
            await challenges.TryUpdateCreatorDisplayNameAsync(
                normalized.PlayerId,
                normalized.PlayerName,
                cancellationToken);
        }
        catch (Exception ex)
        {
            logger.LogWarning(
                ex,
                "Challenge creator display name update failed: PlayerId={PlayerId}, PlayerName={PlayerName}",
                normalized.PlayerId,
                normalized.PlayerName);
        }
    }

    logger.LogInformation(
        "POST /api/scores succeeded: ClientIp={ClientIp}, ModeId={ModeId}, PlayerName={PlayerName}, FinalScore={FinalScore}, Rank={Rank}",
        clientIp,
        normalized.ModeId,
        normalized.PlayerName,
        normalized.FinalScore,
        addResult.Rank);
    return Results.Ok(new { message = "Score accepted.", rank = addResult.Rank });
});

app.MapGet("/api/scores/{modeId}", async (
    string modeId,
    int? top,
    JsonFileScoreStore store,
    HttpContext httpContext,
    ILogger<Program> logger,
    CancellationToken cancellationToken) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    var origin = httpContext.Request.Headers.Origin.ToString();
    var count = Math.Clamp(top ?? 10, 1, 100);

    logger.LogInformation(
        "GET /api/scores/{ModeId} request: ClientIp={ClientIp}, Origin={Origin}, RawModeId={RawModeId}, Top={Top}",
        modeId,
        clientIp,
        string.IsNullOrEmpty(origin) ? "(none)" : origin,
        modeId,
        count);

    var sanitizedModeId = ScoreSanitizer.SanitizeModeId(modeId);
    if (string.IsNullOrEmpty(sanitizedModeId))
    {
        logger.LogWarning(
            "GET /api/scores rejected: ClientIp={ClientIp}, RawModeId={RawModeId}, Error=ModeId is required",
            clientIp,
            modeId);
        return Results.BadRequest(new { error = "ModeId is required." });
    }

    if (sanitizedModeId != modeId)
    {
        logger.LogInformation(
            "GET /api/scores normalized ModeId: raw='{RawModeId}' -> '{SanitizedModeId}'",
            modeId,
            sanitizedModeId);
    }

    var entries = await store.GetTopAsync(sanitizedModeId, count, cancellationToken);
    logger.LogInformation(
        "GET /api/scores/{ModeId} succeeded: ClientIp={ClientIp}, ReturnedCount={ReturnedCount}",
        sanitizedModeId,
        clientIp,
        entries.Count);
    return Results.Ok(entries);
});

app.MapGet("/api/players/scores", async (
    string? name,
    int? top,
    string? mode,
    JsonFileScoreStore store,
    ChallengeStore challenges,
    HttpContext httpContext,
    ILogger<Program> logger,
    CancellationToken cancellationToken) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    var count = Math.Clamp(top ?? JsonFileScoreStore.MaxPersonalRecords, 1, JsonFileScoreStore.MaxPersonalRecords);
    var sanitizedName = ScoreSanitizer.SanitizePlayerNameQuery(name);
    var modeId = ScoreSanitizer.SanitizeModeId(mode);

    logger.LogInformation(
        "GET /api/players/scores request: ClientIp={ClientIp}, PlayerName={PlayerName}, ModeId={ModeId}, Top={Top}",
        clientIp,
        string.IsNullOrEmpty(sanitizedName) ? "(none)" : sanitizedName,
        string.IsNullOrEmpty(modeId) ? "(all)" : modeId,
        count);

    if (string.IsNullOrEmpty(sanitizedName))
    {
        logger.LogWarning(
            "GET /api/players/scores rejected: ClientIp={ClientIp}, Error=PlayerName is required",
            clientIp);
        return Results.BadRequest(new { error = "PlayerName is required." });
    }

    var entries = await store.GetForPlayerNameAsync(
        sanitizedName,
        count,
        string.IsNullOrEmpty(modeId) ? null : modeId,
        cancellationToken);
    await AttachChallengeLabelsAsync(entries, challenges, cancellationToken);

    logger.LogInformation(
        "GET /api/players/scores succeeded: ClientIp={ClientIp}, PlayerName={PlayerName}, ReturnedCount={ReturnedCount}",
        clientIp,
        sanitizedName,
        entries.Count);
    return Results.Ok(entries);
});

app.MapPost("/api/replays", async (
    ReplaySubmission submission,
    JsonFileScoreStore store,
    HttpContext httpContext,
    ILogger<Program> logger,
    CancellationToken cancellationToken) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    var origin = httpContext.Request.Headers.Origin.ToString();
    var checksum = (submission.Checksum ?? string.Empty).Trim();
    var modeId = ScoreSanitizer.SanitizeModeId(submission.ModeId ?? string.Empty);

    logger.LogInformation(
        "POST /api/replays request: ClientIp={ClientIp}, Origin={Origin}, Checksum={Checksum}, ModeId={ModeId}",
        clientIp,
        string.IsNullOrEmpty(origin) ? "(none)" : origin,
        checksum,
        modeId);

    if (string.IsNullOrEmpty(checksum))
        return Results.BadRequest(new { error = "Checksum is required." });
    if (string.IsNullOrEmpty(modeId))
        return Results.BadRequest(new { error = "ModeId is required." });
    if (submission.Replay.ValueKind is JsonValueKind.Undefined or JsonValueKind.Null)
        return Results.BadRequest(new { error = "Replay body is required." });

    string replayJson;
    try
    {
        replayJson = submission.Replay.GetRawText();
    }
    catch (Exception)
    {
        return Results.BadRequest(new { error = "Replay JSON is invalid." });
    }

    var (ok, error) = await store.TryAttachReplayAsync(checksum, modeId, replayJson, cancellationToken);
    if (!ok)
    {
        logger.LogWarning(
            "POST /api/replays rejected: ClientIp={ClientIp}, Checksum={Checksum}, ModeId={ModeId}, Error={Error}",
            clientIp,
            checksum,
            modeId,
            error);
        var conflict = error.Contains("No score found", StringComparison.OrdinalIgnoreCase)
            || error.Contains("does not match", StringComparison.OrdinalIgnoreCase);
        return conflict
            ? Results.Conflict(new { error })
            : Results.BadRequest(new { error });
    }

    logger.LogInformation(
        "POST /api/replays succeeded: ClientIp={ClientIp}, Checksum={Checksum}, ModeId={ModeId}",
        clientIp,
        checksum,
        modeId);
    return Results.Ok(new { message = "Replay accepted.", checksum });
});

app.MapGet("/api/replays/{checksum}", async (
    string checksum,
    JsonFileScoreStore store,
    HttpContext httpContext,
    ILogger<Program> logger,
    CancellationToken cancellationToken) =>
{
    var clientIp = httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    var safeChecksum = (checksum ?? string.Empty).Trim();

    logger.LogInformation(
        "GET /api/replays request: ClientIp={ClientIp}, Checksum={Checksum}",
        clientIp,
        safeChecksum);

    var replayJson = await store.GetReplayJsonAsync(safeChecksum, cancellationToken);
    if (replayJson == null)
    {
        logger.LogWarning(
            "GET /api/replays not found: ClientIp={ClientIp}, Checksum={Checksum}",
            clientIp,
            safeChecksum);
        return Results.NotFound(new { error = "Replay not found." });
    }

    return Results.Content(replayJson, "application/json");
});

app.Run();

static async Task AttachChallengeLabelsAsync(
    IReadOnlyList<PersonalScoreEntry> entries,
    ChallengeStore challenges,
    CancellationToken cancellationToken)
{
    var cache = new Dictionary<string, ChallengeDto?>(StringComparer.OrdinalIgnoreCase);
    foreach (var entry in entries)
    {
        if (!ChallengeStore.IsChallengeModeId(entry.ModeId))
            continue;
        if (!cache.TryGetValue(entry.ModeId, out var challenge))
        {
            challenge = await challenges.TryGetAsync(entry.ModeId, cancellationToken);
            cache[entry.ModeId] = challenge;
        }

        if (challenge == null)
            continue;
        entry.ChallengeName = challenge.Name;
        entry.Family = challenge.Family;
        entry.Difficulty = challenge.Difficulty;
        entry.PeriodUnix = challenge.PeriodUnix;
    }
}

static async Task<int> ResolveLevelCapAsync(
    string? modeId,
    ChallengeStore challenges,
    CancellationToken cancellationToken)
{
    var sanitized = ScoreSanitizer.SanitizeModeId(modeId);
    if (!ChallengeStore.IsChallengeModeId(sanitized))
        return ScoreSanitizer.LevelCapForModeId(sanitized);

    var challenge = await challenges.TryGetAsync(sanitized, cancellationToken);
    return ScoreSanitizer.LevelCapForDifficulty(challenge?.Difficulty);
}
