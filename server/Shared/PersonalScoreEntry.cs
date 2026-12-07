using System.Text.Json.Serialization;

namespace Tetris.Highscores.Shared;

/// <summary>One of a player's submitted scores, across every board.</summary>
public sealed class PersonalScoreEntry
{
    /// <summary>1-based rank on that score's own board.</summary>
    public int Rank { get; set; }
    public string ModeId { get; set; } = string.Empty;
    public string PlayerName { get; set; } = string.Empty;
    public int FinalScore { get; set; }
    public int LinesCleared { get; set; }
    public int Level { get; set; }
    public float ElapsedSeconds { get; set; }
    public DateTimeOffset SubmittedAt { get; set; }
    public string Checksum { get; set; } = string.Empty;
    public bool HasReplay { get; set; }

    /// <summary>Set for private challenge boards so the client can label the row.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? ChallengeName { get; set; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? Family { get; set; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? Difficulty { get; set; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public long? PeriodUnix { get; set; }
}
