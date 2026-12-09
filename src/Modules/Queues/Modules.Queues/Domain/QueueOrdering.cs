using FSH.Modules.Queues.Contracts.Dtos;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// Who is called next. Pure functions, unit tested.
/// <list type="bullet">
/// <item>Urgent tickets always go first.</item>
/// <item>Priority tickets are ordered as if they arrived <c>boost</c> minutes earlier: they pass people
/// who just arrived, not people who have waited long (nobody waits forever).</item>
/// <item>An appointment checked in on time keeps its slot; early arrivals do not jump people already
/// waiting before their slot; late beyond the grace minutes counts as a walk-in.</item>
/// </list>
/// </summary>
public static class QueueOrdering
{
    public static DateTime ReferenceTime(DateTime issuedAtUtc, DateTime? scheduledAtUtc, int graceMinutes)
    {
        if (scheduledAtUtc is not DateTime scheduled) return issuedAtUtc;
        return issuedAtUtc <= scheduled.AddMinutes(graceMinutes) ? scheduled : issuedAtUtc;
    }

    public static (int Tier, DateTime Key) SortKey(TicketPriority priority, DateTime referenceAtUtc, int boostMinutes)
    {
        int tier = priority == TicketPriority.Urgent ? 0 : 1;
        DateTime key = priority == TicketPriority.Priority ? referenceAtUtc.AddMinutes(-boostMinutes) : referenceAtUtc;
        return (tier, key);
    }

    /// <summary>Waiting tickets in call order (ties: earlier issue, then number).</summary>
    public static List<Ticket> Order(IEnumerable<Ticket> waiting, int boostMinutes) =>
        waiting
            .Select(t => (Ticket: t, Key: SortKey(t.Priority, t.ReferenceAtUtc, boostMinutes)))
            .OrderBy(x => x.Key.Tier)
            .ThenBy(x => x.Key.Key)
            .ThenBy(x => x.Ticket.IssuedAtUtc)
            .ThenBy(x => x.Ticket.Sequence)
            .Select(x => x.Ticket)
            .ToList();

    /// <summary>
    /// People ahead in the same service and estimated minutes: (ahead + 1) × average minutes,
    /// divided among the open counters of the service (at least one).
    /// </summary>
    public static TicketPositionDto Position(int ahead, int averageMinutes, int openCounters) =>
        new(ahead, (int)Math.Ceiling((ahead + 1) * (double)averageMinutes / Math.Max(1, openCounters)));
}
