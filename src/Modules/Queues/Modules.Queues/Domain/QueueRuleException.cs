using System.Net;
using FSH.Framework.Core.Exceptions;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// A queue rule was violated (counter busy, ticket already called, service closed…). Maps to 409.
/// <c>codes</c> are stable identifiers the apps translate (ProblemDetails <c>errors</c>).
/// </summary>
public sealed class QueueRuleException : CustomException
{
    public QueueRuleException()
        : this("A queue rule was violated.")
    {
    }

    public QueueRuleException(string message)
        : base(message, (IEnumerable<string>?)null, HttpStatusCode.Conflict)
    {
    }

    public QueueRuleException(string message, string code)
        : base(message, [code], HttpStatusCode.Conflict)
    {
    }

    public QueueRuleException(string message, Exception innerException)
        : base(message, innerException, HttpStatusCode.Conflict)
    {
    }
}

/// <summary>Error codes sent to the apps with a 409.</summary>
public static class QueueErrorCodes
{
    public const string ServiceClosed = "queues.service.closed";
    public const string RemoteNotAllowed = "queues.remote.disabled";
    public const string TooFar = "queues.remote.distance";
    public const string QrNotAllowed = "queues.qr.disabled";
    public const string QrTooFar = "queues.qr.distance";
    public const string AlreadyWaiting = "queues.ticket.duplicate";
    public const string CounterBusy = "queues.counter.busy";
    public const string CounterClosed = "queues.counter.closed";
    public const string SlotTaken = "queues.appointment.slot_taken";
    public const string BookingTooFarAhead = "queues.appointment.too_far_ahead";
    public const string BookingLimit = "queues.appointment.limit";
    public const string AppointmentNotBooked = "queues.appointment.not_booked";
    public const string CancelTooLate = "queues.appointment.cancel_too_late";
    public const string CheckInTooEarly = "queues.checkin.too_early";
    public const string CheckInTooLate = "queues.checkin.too_late";
    public const string CheckInNotAvailable = "queues.checkin.unavailable";
}
