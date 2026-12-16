using System.Security.Cryptography;
using FSH.Framework.Core.Domain;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// A physical call button (a commercial Wi-Fi button such as a Shelly) bound to a room or desk. The
/// button calls a secret URL per gesture: single press = close the current visitor and call the next,
/// double press = call the current visitor again. Only the SHA-256 hash of the secret is stored.
/// </summary>
public sealed class CounterButton : AggregateRoot<Guid>, IGlobalEntity
{
    public const int MaxNameLength = 60;

    /// <summary>Presses closer than this to the previous one are ignored (bounces, retries, impatience).</summary>
    public static readonly TimeSpan DebounceWindow = TimeSpan.FromSeconds(3);

    public string TenantId { get; private set; } = default!;
    public Guid SiteId { get; private set; }
    public Guid CounterId { get; private set; }
    public string Name { get; private set; } = default!;
    public string TokenHash { get; private set; } = default!;
    public DateTime CreatedAtUtc { get; private set; }
    public DateTime? LastPressedAtUtc { get; private set; }

    private CounterButton() { }

    public static (CounterButton Button, string Token) Create(Counter counter, string name, DateTime nowUtc)
    {
        ArgumentNullException.ThrowIfNull(counter);
        var button = new CounterButton
        {
            Id = Guid.CreateVersion7(),
            TenantId = counter.TenantId,
            SiteId = counter.SiteId,
            CounterId = counter.Id,
            CreatedAtUtc = nowUtc,
        };
        button.Rename(name);
        return (button, button.RenewToken());
    }

    public void Rename(string name)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        Name = name.Trim();
    }

    /// <summary>A new secret: the old URLs stop working at once.</summary>
    public string RenewToken()
    {
        string token = NewToken();
        TokenHash = Device.HashToken(token);
        return token;
    }

    /// <summary>URL-safe, no padding: it travels in the URL path the button calls.</summary>
    public static string NewToken() =>
        Convert.ToBase64String(RandomNumberGenerator.GetBytes(24)).Replace('+', '-').Replace('/', '_').TrimEnd('=');

    public static bool IsDebounced(DateTime? lastPressedUtc, DateTime nowUtc) =>
        lastPressedUtc is not null && nowUtc - lastPressedUtc.Value < DebounceWindow && nowUtc >= lastPressedUtc.Value;
}
