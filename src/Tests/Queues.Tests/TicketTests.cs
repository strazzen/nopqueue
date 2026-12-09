using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;

namespace Queues.Tests;

public sealed class TicketTests
{
    private static readonly DateTime Now = new(2026, 12, 7, 9, 0, 0, DateTimeKind.Utc);
    private static readonly QueueService Service = QueueService.Create("acme", Guid.NewGuid(), "b", "Prelievi", null, 5, false, 0);

    private static Ticket New() =>
        Ticket.Issue("acme", Guid.NewGuid(), Service, DateOnly.FromDateTime(Now), 7, TicketPriority.Normal, TicketSource.Kiosk, Now);

    [Fact]
    public void Number_is_the_service_letter_and_three_digits() => New().Number.ShouldBe("B007");

    [Fact]
    public void Call_serve_complete()
    {
        Ticket t = New();
        Guid counter = Guid.NewGuid();
        t.Call(counter, null, Now.AddMinutes(3));
        t.Status.ShouldBe(TicketStatus.Called);
        t.CounterId.ShouldBe(counter);
        t.Recall(Now.AddMinutes(4));
        t.RecallCount.ShouldBe(1);
        t.Start(Now.AddMinutes(5));
        t.Complete(Now.AddMinutes(9));
        t.Status.ShouldBe(TicketStatus.Done);
        t.IsOpen.ShouldBeFalse();
    }

    [Fact]
    public void A_waiting_ticket_cannot_be_completed() =>
        Should.Throw<QueueRuleException>(() => New().Complete(Now));

    [Fact]
    public void No_show_can_be_requeued_with_its_original_reference()
    {
        Ticket t = New();
        t.Call(Guid.NewGuid(), null, Now.AddMinutes(1));
        t.MarkNoShow(Now.AddMinutes(3));
        t.Requeue();
        t.Status.ShouldBe(TicketStatus.Waiting);
        t.CounterId.ShouldBeNull();
        t.ReferenceAtUtc.ShouldBe(Now);
    }

    [Fact]
    public void Transfer_keeps_number_and_goes_back_waiting()
    {
        Ticket t = New();
        t.Call(Guid.NewGuid(), null, Now);
        Guid other = Guid.NewGuid();
        t.Transfer(other);
        t.ServiceId.ShouldBe(other);
        t.IssuedServiceId.ShouldBe(Service.Id);
        t.Number.ShouldBe("B007");
        t.Status.ShouldBe(TicketStatus.Waiting);
    }

    [Fact]
    public void Expire_closes_only_open_tickets()
    {
        Ticket t = New();
        t.Expire(Now);
        t.Status.ShouldBe(TicketStatus.Cancelled);
    }
}
