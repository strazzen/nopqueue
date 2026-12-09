using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;

namespace Queues.Tests;

public sealed class QueueOrderingTests
{
    private static readonly DateTime T0 = new(2026, 12, 7, 9, 0, 0, DateTimeKind.Utc);
    private static readonly QueueService Service = QueueService.Create("acme", Guid.NewGuid(), "A", "Anagrafe", null, 10, true, 0);

    private static Ticket At(int minutes, int sequence, TicketPriority priority = TicketPriority.Normal, DateTime? scheduled = null) =>
        Ticket.Issue("acme", Guid.NewGuid(), Service, DateOnly.FromDateTime(T0), sequence, priority, TicketSource.Kiosk,
            T0.AddMinutes(minutes), null, scheduled, 10);

    [Fact]
    public void Normal_tickets_are_called_in_arrival_order()
    {
        Ticket a = At(0, 1), b = At(5, 2), c = At(10, 3);
        QueueOrdering.Order([c, a, b], 20).ShouldBe([a, b, c]);
    }

    [Fact]
    public void Urgent_goes_first_whatever_the_time()
    {
        Ticket early = At(0, 1), urgent = At(30, 2, TicketPriority.Urgent);
        QueueOrdering.Order([early, urgent], 20)[0].ShouldBe(urgent);
    }

    [Fact]
    public void Priority_passes_recent_arrivals_but_not_who_waited_longer_than_the_boost()
    {
        Ticket longWait = At(0, 1);     // 25' before the priority ticket
        Ticket recent = At(15, 2);      // 10' before
        Ticket priority = At(25, 3, TicketPriority.Priority);
        QueueOrdering.Order([recent, priority, longWait], 20).ShouldBe([longWait, priority, recent]);
    }

    [Fact]
    public void Appointment_on_time_keeps_its_slot_late_beyond_grace_is_a_walk_in()
    {
        DateTime slot = T0.AddMinutes(30);
        QueueOrdering.ReferenceTime(T0.AddMinutes(35), slot, 10).ShouldBe(slot);
        QueueOrdering.ReferenceTime(T0.AddMinutes(45), slot, 10).ShouldBe(T0.AddMinutes(45));
        // Early: ordered by the slot, so it does not jump people already waiting before it.
        QueueOrdering.ReferenceTime(T0, slot, 10).ShouldBe(slot);
    }

    [Theory]
    [InlineData(0, 10, 1, 10)]
    [InlineData(4, 10, 1, 50)]
    [InlineData(4, 10, 2, 25)]
    [InlineData(3, 7, 0, 28)]
    public void Estimate_shares_the_queue_among_open_counters(int ahead, int average, int open, int expected) =>
        QueueOrdering.Position(ahead, average, open).EstimateMinutes.ShouldBe(expected);
}
