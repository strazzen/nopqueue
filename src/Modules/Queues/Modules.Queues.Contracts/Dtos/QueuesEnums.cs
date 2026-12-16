using System.Text.Json.Serialization;

namespace FSH.Modules.Queues.Contracts.Dtos;

/// <summary>0 normal, 1 priority (disability, pregnancy, elderly…), 2 urgent (staff only).</summary>
[JsonConverter(typeof(JsonStringEnumConverter))]
public enum TicketPriority
{
    Normal = 0,
    Priority = 1,
    Urgent = 2
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum TicketStatus
{
    Waiting = 0,
    Called = 1,
    Serving = 2,
    Done = 3,
    NoShow = 4,
    Cancelled = 5
}

/// <summary>Where a ticket came from.</summary>
[JsonConverter(typeof(JsonStringEnumConverter))]
public enum TicketSource
{
    Kiosk = 0,
    App = 1,
    Desk = 2,
    Appointment = 3,
    /// <summary>From the web page of the site's QR code (no app, no account).</summary>
    Qr = 4
}

/// <summary>A desk ("Sportello") or a room ("Ambulatorio"): changes only how boards and voice name it.</summary>
[JsonConverter(typeof(JsonStringEnumConverter))]
public enum CounterKind
{
    Desk = 0,
    Room = 1
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum DeviceKind
{
    /// <summary>Waiting-room board (Android TV app).</summary>
    Board = 0,
    /// <summary>Ticket kiosk.</summary>
    Kiosk = 1
}

/// <summary>Booked → CheckedIn (the ticket takes over) or Cancelled / NoShow (never checked in).</summary>
[JsonConverter(typeof(JsonStringEnumConverter))]
public enum AppointmentStatus
{
    Booked = 0,
    CheckedIn = 1,
    Cancelled = 2,
    NoShow = 3
}

/// <summary>Gesture of a physical call button.</summary>
[JsonConverter(typeof(JsonStringEnumConverter))]
public enum ButtonGesture
{
    /// <summary>Close the current visitor and call the next.</summary>
    Next = 0,
    /// <summary>Call the current visitor again.</summary>
    Recall = 1
}
