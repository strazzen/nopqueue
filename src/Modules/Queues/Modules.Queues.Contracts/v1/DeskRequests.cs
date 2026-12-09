using FSH.Modules.Queues.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Queues.Contracts.v1;

// Company staff at a counter.

public sealed record OpenCounterCommand(Guid CounterId) : ICommand<Unit>;

public sealed record CloseCounterCommand(Guid CounterId) : ICommand<Unit>;

public sealed record GetCounterBoardQuery(Guid CounterId) : IQuery<CounterBoardDto>;

/// <summary>Calls the best waiting ticket for the counter; null when nobody waits.</summary>
public sealed record CallNextTicketCommand(Guid CounterId) : ICommand<StaffTicketDto?>;

/// <summary>Calls a specific waiting ticket to the counter.</summary>
public sealed record CallTicketCommand(Guid TicketId, Guid CounterId) : ICommand<StaffTicketDto>;

public enum TicketAction
{
    Recall = 0,
    Start = 1,
    Complete = 2,
    NoShow = 3,
    Cancel = 4,
    Requeue = 5
}

public sealed record ApplyTicketActionCommand(Guid TicketId, TicketAction Action) : ICommand<StaffTicketDto>;

/// <summary>Moves a ticket to another service of the same site, keeping its place in line.</summary>
public sealed record TransferTicketCommand(Guid TicketId, Guid ServiceId) : ICommand<StaffTicketDto>;

public sealed record SetTicketPriorityCommand(Guid TicketId, TicketPriority Priority) : ICommand<StaffTicketDto>;

/// <summary>A ticket issued at the desk (urgent allowed), for walk-ins without the kiosk.</summary>
public sealed record IssueDeskTicketCommand(Guid ServiceId, TicketPriority Priority) : ICommand<PublicTicketDto>;
