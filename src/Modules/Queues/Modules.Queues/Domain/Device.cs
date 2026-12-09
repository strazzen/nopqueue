using System.Security.Cryptography;
using System.Text;
using FSH.Framework.Core.Domain;
using FSH.Modules.Queues.Contracts.Dtos;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// A waiting-room board (Android TV) or a kiosk. It registers by itself and shows a pairing code;
/// a staff member pairs it to a site of their company. It authenticates with a random token, of
/// which only the SHA-256 hash is stored.
/// </summary>
public sealed class Device : AggregateRoot<Guid>, IGlobalEntity
{
    public const int PairingCodeLength = 6;
    public const int MaxNameLength = 60;
    public const int MaxVoiceRepeat = 3;
    /// <summary>An unpaired registration can be paired for this long.</summary>
    public static readonly TimeSpan PairingWindow = TimeSpan.FromHours(24);

    // No 0/O, 1/I/L: the code is read off a TV across a room.
    private const string CodeAlphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";

    public DeviceKind Kind { get; private set; }
    public string TokenHash { get; private set; } = default!;
    public string? PairingCode { get; private set; }
    public DateTime CreatedAtUtc { get; private set; }
    public string? TenantId { get; private set; }
    public Guid? SiteId { get; private set; }
    public string? Name { get; private set; }
    public DateTime? PairedAtUtc { get; private set; }
    public DateTime? RevokedAtUtc { get; private set; }
    public DateTime? LastSeenUtc { get; private set; }

    public bool VoiceEnabled { get; private set; }
    public string VoiceLanguage { get; private set; } = "it-IT";
    public bool ChimeEnabled { get; private set; }
    public int VoiceRepeat { get; private set; }
    /// <summary>Counters a board shows (empty = all of the site).</summary>
    public List<Guid> CounterIds { get; private set; } = [];
    /// <summary>Services a kiosk issues / a board lists (empty = all of the site).</summary>
    public List<Guid> ServiceIds { get; private set; } = [];

    private Device() { }

    public bool IsPaired => PairedAtUtc is not null && RevokedAtUtc is null;

    public static (Device Device, string Token) Register(DeviceKind kind, DateTime nowUtc)
    {
        string token = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32))
            .Replace('+', '-').Replace('/', '_').TrimEnd('=');
        var device = new Device
        {
            Id = Guid.CreateVersion7(),
            Kind = kind,
            TokenHash = HashToken(token),
            PairingCode = NewPairingCode(),
            CreatedAtUtc = nowUtc,
            VoiceEnabled = true,
            ChimeEnabled = true,
            VoiceRepeat = 1,
        };
        return (device, token);
    }

    public static string HashToken(string token)
    {
        ArgumentNullException.ThrowIfNull(token);
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
    }

    public static string NewPairingCode() =>
        new(Enumerable.Range(0, PairingCodeLength).Select(_ => CodeAlphabet[RandomNumberGenerator.GetInt32(CodeAlphabet.Length)]).ToArray());

    public static string NormalizeCode(string code) =>
        new((code ?? string.Empty).ToUpperInvariant().Where(char.IsLetterOrDigit).ToArray());

    public bool CanBePaired(DateTime nowUtc) =>
        PairedAtUtc is null && RevokedAtUtc is null && nowUtc - CreatedAtUtc <= PairingWindow;

    public void Pair(string tenantId, Guid siteId, string name, DeviceSettingsDto settings, DateTime nowUtc)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        if (!CanBePaired(nowUtc))
        {
            throw new QueueRuleException("This pairing code has expired or was already used.");
        }
        TenantId = tenantId;
        SiteId = siteId;
        PairedAtUtc = nowUtc;
        PairingCode = null;
        Configure(name, settings);
    }

    public void Configure(string name, DeviceSettingsDto settings)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        ArgumentNullException.ThrowIfNull(settings);
        Name = name.Trim();
        VoiceEnabled = settings.VoiceEnabled;
        VoiceLanguage = string.IsNullOrWhiteSpace(settings.VoiceLanguage) ? "it-IT" : settings.VoiceLanguage.Trim();
        ChimeEnabled = settings.ChimeEnabled;
        VoiceRepeat = Math.Clamp(settings.VoiceRepeat, 1, MaxVoiceRepeat);
        CounterIds = settings.CounterIds.Distinct().ToList();
        ServiceIds = settings.ServiceIds.Distinct().ToList();
    }

    public void Revoke(DateTime nowUtc) => RevokedAtUtc ??= nowUtc;

    public void Seen(DateTime nowUtc)
    {
        // Avoid a write per poll: once a minute is plenty for "last seen".
        if (LastSeenUtc is null || nowUtc - LastSeenUtc > TimeSpan.FromMinutes(1)) LastSeenUtc = nowUtc;
    }

    public DeviceSettingsDto Settings =>
        new(VoiceEnabled, VoiceLanguage, ChimeEnabled, VoiceRepeat, CounterIds, ServiceIds);
}
