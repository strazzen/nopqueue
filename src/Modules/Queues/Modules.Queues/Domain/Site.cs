using System.Security.Cryptography;
using FSH.Framework.Core.Domain;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// A physical place of a company (tenant): hospital, clinic, office. Holds the time zone every
/// queue time is expressed in, and the radius within which visitors may take a ticket from the app.
/// </summary>
public sealed class Site : AggregateRoot<Guid>, IGlobalEntity
{
    public const int MaxNameLength = 120;
    public const int MaxAddressLength = 200;
    public const int MaxCityLength = 100;
    public const double MaxRemoteRadiusKm = 200;
    public const string DefaultTimeZoneId = "Europe/Rome";

    /// <summary>Tenant id of the company.</summary>
    public string TenantId { get; private set; } = default!;
    public string Name { get; private set; } = default!;
    public string? Address { get; private set; }
    public string? City { get; private set; }
    public double? Latitude { get; private set; }
    public double? Longitude { get; private set; }
    public string TimeZoneId { get; private set; } = default!;
    /// <summary>Null = no tickets from the app. Needs coordinates.</summary>
    public double? RemoteRadiusKm { get; private set; }
    public bool IsActive { get; private set; }
    public DateTime CreatedAtUtc { get; private set; }
    /// <summary>
    /// Secret code of the printed QR (poster at the entrance): it opens the web page where a visitor
    /// without the app takes a number. Kept when the QR is switched off, replaced only on request.
    /// </summary>
    public string? QrCode { get; private set; }
    public bool QrEnabled { get; private set; }

    private Site() { }

    public static Site Create(string tenantId, string name, string? address, string? city,
        double? latitude, double? longitude, string timeZoneId, double? remoteRadiusKm)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        var site = new Site
        {
            Id = Guid.CreateVersion7(),
            TenantId = tenantId,
            IsActive = true,
            CreatedAtUtc = DateTime.UtcNow,
        };
        site.Update(name, address, city, latitude, longitude, timeZoneId, remoteRadiusKm, true);
        return site;
    }

    public void Update(string name, string? address, string? city, double? latitude, double? longitude,
        string timeZoneId, double? remoteRadiusKm, bool isActive)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        if (!QueueClock.IsKnownTimeZone(timeZoneId))
        {
            throw new QueueRuleException($"Unknown time zone '{timeZoneId}'.");
        }
        if ((latitude is null) != (longitude is null))
        {
            throw new QueueRuleException("Latitude and longitude go together.");
        }
        if (remoteRadiusKm is not null && latitude is null)
        {
            throw new QueueRuleException("Tickets from the app need the site's coordinates.");
        }
        if (QrEnabled && latitude is null)
        {
            throw new QueueRuleException("The QR code checks the phone's position: switch it off before removing the site's coordinates.");
        }

        Name = name.Trim();
        Address = string.IsNullOrWhiteSpace(address) ? null : address.Trim();
        City = string.IsNullOrWhiteSpace(city) ? null : city.Trim();
        Latitude = latitude;
        Longitude = longitude;
        TimeZoneId = timeZoneId;
        RemoteRadiusKm = remoteRadiusKm;
        IsActive = isActive;
    }

    public const int QrCodeLength = 16;
    private const string QrAlphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";

    /// <summary>Switches the QR on (a code is made the first time). Needs the coordinates: the page checks the phone's position.</summary>
    public void EnableQr()
    {
        if (Latitude is null || Longitude is null)
        {
            throw new QueueRuleException("The QR code needs the site's coordinates: tickets are given only to phones at the site.");
        }
        QrCode ??= NewQrCode();
        QrEnabled = true;
    }

    public void DisableQr() => QrEnabled = false;

    /// <summary>A new code: the printed posters with the old one stop working.</summary>
    public void RenewQr() => QrCode = NewQrCode();

    public static string NewQrCode() =>
        new(Enumerable.Range(0, QrCodeLength).Select(_ => QrAlphabet[RandomNumberGenerator.GetInt32(QrAlphabet.Length)]).ToArray());

    public static string NormalizeQrCode(string? code) =>
        new((code ?? string.Empty).ToUpperInvariant().Where(char.IsLetterOrDigit).ToArray());
}
