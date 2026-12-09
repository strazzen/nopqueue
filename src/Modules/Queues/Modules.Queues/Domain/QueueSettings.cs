using FSH.Framework.Core.Domain;

namespace FSH.Modules.Queues.Domain;

/// <summary>Queue rules of a company. One row per tenant, defaults until first saved.</summary>
public sealed class QueueSettings : AggregateRoot<Guid>, IGlobalEntity
{
    public const int DefaultPriorityBoostMinutes = 20;
    public const int DefaultBookingGraceMinutes = 10;
    public const int DefaultNearThreshold = 3;
    public const int DefaultRetentionDays = 365;
    public const int DefaultMaxBookingDaysAhead = 60;
    public const int DefaultCancelHoursBefore = 2;
    public const int DefaultCheckInEarlyMinutes = 60;
    public const int DefaultCheckInRadiusMeters = 300;

    public string TenantId { get; private set; } = default!;
    /// <summary>A priority ticket is ordered as if it arrived this many minutes earlier.</summary>
    public int PriorityBoostMinutes { get; private set; }
    /// <summary>Late check-in tolerated on an appointment before it counts as a walk-in.</summary>
    public int BookingGraceMinutes { get; private set; }
    /// <summary>Visitors with the app get a push when fewer than this many people are ahead.</summary>
    public int NearThreshold { get; private set; }
    /// <summary>Closed tickets (anonymous) are kept this long for statistics.</summary>
    public int RetentionDays { get; private set; }
    /// <summary>Visitors book at most this many days ahead (the staff has no limit).</summary>
    public int MaxBookingDaysAhead { get; private set; }
    /// <summary>Visitors cancel from the app up to this many hours before the appointment.</summary>
    public int CancelHoursBefore { get; private set; }
    /// <summary>Check-in (app or kiosk) opens this many minutes before the appointment.</summary>
    public int CheckInEarlyMinutes { get; private set; }
    /// <summary>Check-in from the app: the phone must be this close to the site.</summary>
    public int CheckInRadiusMeters { get; private set; }

    private QueueSettings() { }

    public static QueueSettings CreateDefault(string tenantId)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        return new QueueSettings
        {
            Id = Guid.CreateVersion7(),
            TenantId = tenantId,
            PriorityBoostMinutes = DefaultPriorityBoostMinutes,
            BookingGraceMinutes = DefaultBookingGraceMinutes,
            NearThreshold = DefaultNearThreshold,
            RetentionDays = DefaultRetentionDays,
            MaxBookingDaysAhead = DefaultMaxBookingDaysAhead,
            CancelHoursBefore = DefaultCancelHoursBefore,
            CheckInEarlyMinutes = DefaultCheckInEarlyMinutes,
            CheckInRadiusMeters = DefaultCheckInRadiusMeters,
        };
    }

    public void Update(int priorityBoostMinutes, int bookingGraceMinutes, int nearThreshold, int retentionDays,
        int maxBookingDaysAhead, int cancelHoursBefore, int checkInEarlyMinutes, int checkInRadiusMeters)
    {
        CheckInRadiusMeters = checkInRadiusMeters;
        MaxBookingDaysAhead = maxBookingDaysAhead;
        CancelHoursBefore = cancelHoursBefore;
        CheckInEarlyMinutes = checkInEarlyMinutes;
        PriorityBoostMinutes = priorityBoostMinutes;
        BookingGraceMinutes = bookingGraceMinutes;
        NearThreshold = nearThreshold;
        RetentionDays = retentionDays;
    }
}
