using FSH.Framework.Core.Domain;
using FSH.Modules.Queues.Contracts.Dtos;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// A place in the queue of a service. The number (A012) is the only thing shown in the waiting
/// room. Kiosk and desk tickets are anonymous; app tickets carry the visitor's user id (to push and
/// to list them in the app), never a name.
/// </summary>
public sealed class Ticket : AggregateRoot<Guid>, IGlobalEntity
{
    public string TenantId { get; private set; } = default!;
    public Guid SiteId { get; private set; }
    public Guid ServiceId { get; private set; }
    /// <summary>Service that issued the number: numbering is per issuing service and day, so a transfer keeps it.</summary>
    public Guid IssuedServiceId { get; private set; }
    /// <summary>Local day of issue: numbers restart every day.</summary>
    public DateOnly Day { get; private set; }
    public int Sequence { get; private set; }
    public string Number { get; private set; } = default!;
    public TicketPriority Priority { get; private set; }
    public TicketStatus Status { get; private set; }
    public TicketSource Source { get; private set; }
    public DateTime IssuedAtUtc { get; private set; }
    /// <summary>Ordering time: issue time, or the appointment time when checked in on time.</summary>
    public DateTime ReferenceAtUtc { get; private set; }
    public DateTime? CalledAtUtc { get; private set; }
    public DateTime? ServingAtUtc { get; private set; }
    public DateTime? ClosedAtUtc { get; private set; }
    public Guid? CounterId { get; private set; }
    public Guid? OperatorUserId { get; private set; }
    /// <summary>Visitor account (visitors tenant) for app tickets.</summary>
    public Guid? VisitorUserId { get; private set; }
    public DateTime? ScheduledAtUtc { get; private set; }
    /// <summary>Appointment tickets: only this room calls them (the doctor the visit was booked with).</summary>
    public Guid? AssignedCounterId { get; private set; }
    public Guid? AppointmentId { get; private set; }
    /// <summary>
    /// Tickets taken from the web page of the QR: SHA-256 of the secret key the phone keeps to follow
    /// its number (the page has no account). Null for every other ticket.
    /// </summary>
    public string? WebKeyHash { get; private set; }
    public int RecallCount { get; private set; }
    /// <summary>The "almost your turn" push went out.</summary>
    public bool NearNotified { get; private set; }
    /// <summary>Optimistic concurrency (Postgres xmin): two counters never call the same ticket.</summary>
    public uint Version { get; private set; }

    private Ticket() { }

    public static Ticket Issue(string tenantId, Guid siteId, QueueService service, DateOnly day, int sequence,
        TicketPriority priority, TicketSource source, DateTime nowUtc, Guid? visitorUserId = null,
        DateTime? scheduledAtUtc = null, int graceMinutes = 0, Guid? assignedCounterId = null, Guid? appointmentId = null)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        ArgumentNullException.ThrowIfNull(service);
        return new Ticket
        {
            Id = Guid.CreateVersion7(),
            TenantId = tenantId,
            SiteId = siteId,
            ServiceId = service.Id,
            IssuedServiceId = service.Id,
            Day = day,
            Sequence = sequence,
            Number = FormatNumber(service.Code, sequence),
            Priority = priority,
            Status = TicketStatus.Waiting,
            Source = source,
            IssuedAtUtc = nowUtc,
            ReferenceAtUtc = QueueOrdering.ReferenceTime(nowUtc, scheduledAtUtc, graceMinutes),
            VisitorUserId = visitorUserId,
            ScheduledAtUtc = scheduledAtUtc,
            AssignedCounterId = assignedCounterId,
            AppointmentId = appointmentId,
        };
    }

    /// <summary>Gives a web ticket its secret key; returns the key (only its hash is stored).</summary>
    public string AttachWebKey()
    {
        string key = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(32))
            .Replace('+', '-').Replace('/', '_').TrimEnd('=');
        WebKeyHash = Device.HashToken(key);
        return key;
    }

    public static string FormatNumber(string code, int sequence) => $"{code}{sequence:000}";

    public bool IsOpen => Status is TicketStatus.Waiting or TicketStatus.Called or TicketStatus.Serving;

    public void Call(Guid counterId, Guid? operatorUserId, DateTime nowUtc)
    {
        Require(TicketStatus.Waiting);
        Status = TicketStatus.Called;
        CalledAtUtc = nowUtc;
        CounterId = counterId;
        OperatorUserId = operatorUserId;
    }

    public void Recall(DateTime nowUtc)
    {
        Require(TicketStatus.Called);
        CalledAtUtc = nowUtc;
        RecallCount++;
    }

    public void Start(DateTime nowUtc)
    {
        Require(TicketStatus.Called);
        Status = TicketStatus.Serving;
        ServingAtUtc = nowUtc;
    }

    public void Complete(DateTime nowUtc)
    {
        Require(TicketStatus.Called, TicketStatus.Serving);
        ServingAtUtc ??= nowUtc;
        Status = TicketStatus.Done;
        ClosedAtUtc = nowUtc;
    }

    public void MarkNoShow(DateTime nowUtc)
    {
        Require(TicketStatus.Called);
        Status = TicketStatus.NoShow;
        ClosedAtUtc = nowUtc;
    }

    public void Cancel(DateTime nowUtc)
    {
        Require(TicketStatus.Waiting, TicketStatus.Called, TicketStatus.Serving);
        Status = TicketStatus.Cancelled;
        ClosedAtUtc = nowUtc;
    }

    /// <summary>Back in line with its original reference time (e.g. a no-show who turns up).</summary>
    public void Requeue()
    {
        Require(TicketStatus.Called, TicketStatus.NoShow);
        Status = TicketStatus.Waiting;
        CalledAtUtc = null;
        CounterId = null;
        OperatorUserId = null;
        ClosedAtUtc = null;
    }

    /// <summary>To another service of the same site, keeping its seniority and its number.</summary>
    public void Transfer(Guid serviceId)
    {
        Require(TicketStatus.Waiting, TicketStatus.Called, TicketStatus.Serving);
        ServiceId = serviceId;
        AssignedCounterId = null;
        Status = TicketStatus.Waiting;
        CalledAtUtc = null;
        ServingAtUtc = null;
        CounterId = null;
        OperatorUserId = null;
        NearNotified = false;
    }

    public void SetPriority(TicketPriority priority)
    {
        Require(TicketStatus.Waiting);
        Priority = priority;
    }

    public void MarkNearNotified() => NearNotified = true;

    /// <summary>Whether this counter may call the ticket (appointment tickets belong to their room).</summary>
    public bool CallableBy(Guid counterId) => AssignedCounterId is null || AssignedCounterId == counterId;

    /// <summary>Left open past its day: closed as cancelled by the nightly sweep.</summary>
    public void Expire(DateTime nowUtc)
    {
        if (!IsOpen) return;
        Status = TicketStatus.Cancelled;
        ClosedAtUtc = nowUtc;
    }

    private void Require(params TicketStatus[] allowed)
    {
        if (!allowed.Contains(Status))
        {
            throw new QueueRuleException($"Ticket {Number} is {Status}: this action is not allowed.");
        }
    }
}
