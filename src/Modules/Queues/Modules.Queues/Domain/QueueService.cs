using FSH.Framework.Core.Domain;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// What a visitor queues for at a site (Accettazione, Prelievi, Visite…). The code is the letter
/// printed before the ticket number (A012). Tickets are handed out only inside its weekly hours.
/// </summary>
public sealed class QueueService : AggregateRoot<Guid>, IGlobalEntity
{
    public const int MaxCodeLength = 2;
    public const int MaxNameLength = 80;
    public const int MaxDescriptionLength = 200;
    public const int MaxAverageMinutes = 240;

    private readonly List<ServiceHours> _hours = [];

    public string TenantId { get; private set; } = default!;
    public Guid SiteId { get; private set; }
    public string Code { get; private set; } = default!;
    public string Name { get; private set; } = default!;
    public string? Description { get; private set; }
    /// <summary>Average minutes per visitor: drives the wait estimate.</summary>
    public int AverageMinutes { get; private set; }
    /// <summary>Visitors may take a ticket from the app (still within the site radius and hours).</summary>
    public bool AllowRemote { get; private set; }
    /// <summary>Visitors may take a ticket from the web page of the site's QR (still within hours and at the site).</summary>
    public bool AllowQr { get; private set; }
    public bool IsActive { get; private set; }
    public int SortOrder { get; private set; }
    public IReadOnlyCollection<ServiceHours> Hours => _hours;

    private QueueService() { }

    public static QueueService Create(string tenantId, Guid siteId, string code, string name, string? description,
        int averageMinutes, bool allowRemote, int sortOrder, bool allowQr = false)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        var service = new QueueService { Id = Guid.CreateVersion7(), TenantId = tenantId, SiteId = siteId };
        service.Update(code, name, description, averageMinutes, allowRemote, sortOrder, true, allowQr);
        return service;
    }

    public void Update(string code, string name, string? description, int averageMinutes, bool allowRemote, int sortOrder, bool isActive,
        bool allowQr = false)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(code);
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        if (averageMinutes is < 1 or > MaxAverageMinutes)
        {
            throw new QueueRuleException($"Average minutes must be between 1 and {MaxAverageMinutes}.");
        }
        Code = code.Trim().ToUpperInvariant();
        Name = name.Trim();
        Description = string.IsNullOrWhiteSpace(description) ? null : description.Trim();
        AverageMinutes = averageMinutes;
        AllowRemote = allowRemote;
        AllowQr = allowQr;
        SortOrder = sortOrder;
        IsActive = isActive;
    }

    /// <summary>Replaces the weekly windows. Windows of the same day may not overlap.</summary>
    public void SetHours(IEnumerable<(DayOfWeek Day, TimeOnly Start, TimeOnly End)> windows)
    {
        ArgumentNullException.ThrowIfNull(windows);
        var list = windows.OrderBy(w => w.Day).ThenBy(w => w.Start).ToList();
        foreach (var w in list)
        {
            if (w.End <= w.Start)
            {
                throw new QueueRuleException("A window must end after it starts (no windows past midnight).");
            }
        }
        for (int i = 1; i < list.Count; i++)
        {
            if (list[i].Day == list[i - 1].Day && list[i].Start < list[i - 1].End)
            {
                throw new QueueRuleException($"Overlapping windows on {list[i].Day}.");
            }
        }
        _hours.Clear();
        _hours.AddRange(list.Select(w => new ServiceHours(Id, w.Day, w.Start, w.End)));
    }

    /// <summary>True when the local time falls in one of the weekly windows.</summary>
    public bool IsOpenAt(DateTime siteLocal)
    {
        var day = siteLocal.DayOfWeek;
        var time = TimeOnly.FromDateTime(siteLocal);
        return _hours.Any(h => h.Day == day && time >= h.Start && time < h.End);
    }
}

/// <summary>A weekly window of a service, in site local time.</summary>
public sealed class ServiceHours : BaseEntity<Guid>, IGlobalEntity
{
    public Guid ServiceId { get; private set; }
    public DayOfWeek Day { get; private set; }
    public TimeOnly Start { get; private set; }
    public TimeOnly End { get; private set; }

    private ServiceHours() { }

    internal ServiceHours(Guid serviceId, DayOfWeek day, TimeOnly start, TimeOnly end)
    {
        Id = Guid.CreateVersion7();
        ServiceId = serviceId;
        Day = day;
        Start = start;
        End = end;
    }
}
