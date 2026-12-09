using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;

namespace Queues.Tests;

public sealed class AppointmentTests
{
    private const string Rome = "Europe/Rome";
    private static readonly Guid Room = Guid.NewGuid();
    private static readonly QueueService Visits = QueueService.Create("acme", Guid.NewGuid(), "V", "Visite", null, 15, false, 0);
    private static readonly AppointmentType Cardio = AppointmentType.Create(Visits, "Visita cardiologica", null, 30, true, 0);
    private static readonly AppointmentType Check = AppointmentType.Create(Visits, "Controllo", null, 15, true, 1);

    // Wednesday 9 Dec 2026, Rome is UTC+1 in winter.
    private static readonly DateOnly Wednesday = new(2026, 12, 9);
    private static readonly DateTime Early = new(2026, 12, 1, 0, 0, 0, DateTimeKind.Utc);

    private static AgendaWindow Window(TimeOnly start, TimeOnly end, params Guid[] types) =>
        AgendaWindow.Create("acme", Room, DayOfWeek.Wednesday, start, end, types);

    private static DateTime Utc(int hour, int minute) => new(2026, 12, 9, hour, minute, 0, DateTimeKind.Utc);

    [Fact]
    public void Slots_step_by_the_type_duration_from_the_window_start_in_site_local_time()
    {
        var windows = new[] { Window(new TimeOnly(9, 0), new TimeOnly(10, 0), Cardio.Id, Check.Id) };
        var cardio = AppointmentSlots.Free(Wednesday, Rome, windows, Cardio.Id, 30, [], Early);
        cardio.Select(s => s.StartUtc).ShouldBe([Utc(8, 0), Utc(8, 30)]);
        cardio[0].EndUtc.ShouldBe(Utc(8, 30));
        AppointmentSlots.Free(Wednesday, Rome, windows, Check.Id, 15, [], Early).Count.ShouldBe(4);
    }

    [Fact]
    public void Slots_need_a_window_for_the_type_and_the_right_weekday()
    {
        var windows = new[] { Window(new TimeOnly(9, 0), new TimeOnly(10, 0), Check.Id) };
        AppointmentSlots.Free(Wednesday, Rome, windows, Cardio.Id, 30, [], Early).ShouldBeEmpty();
        AppointmentSlots.Free(Wednesday.AddDays(1), Rome, windows, Check.Id, 15, [], Early).ShouldBeEmpty();
    }

    [Fact]
    public void Booked_appointments_blocks_and_the_past_take_slots_away()
    {
        var windows = new[] { Window(new TimeOnly(9, 0), new TimeOnly(11, 0), Check.Id) };
        var busy = new List<AppointmentSlots.Busy>
        {
            new(Utc(8, 15), Utc(8, 45)), // a 30' visit booked over two 15' slots
            new(Utc(9, 30), Utc(10, 0)), // a block
        };
        var free = AppointmentSlots.Free(Wednesday, Rome, windows, Check.Id, 15, busy, Utc(8, 1));
        // 08:00 is past; 08:15 and 08:30 are busy; 09:30 and 09:45 blocked.
        free.Select(s => s.StartUtc).ShouldBe([Utc(8, 45), Utc(9, 0), Utc(9, 15)]);
    }

    [Fact]
    public void A_slot_never_runs_past_the_window_end()
    {
        var windows = new[] { Window(new TimeOnly(9, 0), new TimeOnly(9, 50), Cardio.Id) };
        AppointmentSlots.Free(Wednesday, Rome, windows, Cardio.Id, 30, [], Early).Count.ShouldBe(1);
    }

    [Fact]
    public void Local_times_skipped_by_daylight_saving_are_not_offered()
    {
        // 28 March 2027 in Rome: 02:00 → 03:00.
        var sunday = new DateOnly(2027, 3, 28);
        var window = AgendaWindow.Create("acme", Room, DayOfWeek.Sunday, new TimeOnly(1, 30), new TimeOnly(3, 30), [Cardio.Id]);
        var free = AppointmentSlots.Free(sunday, Rome, [window], Cardio.Id, 30, [], Early);
        // Local 01:30 and 03:00 (UTC 00:30, 01:00); 02:00 and 02:30 do not exist that night.
        free.Select(s => s.StartUtc.Hour * 100 + s.StartUtc.Minute).ShouldBe([30, 100]);
    }

    [Fact]
    public void Overlapping_agenda_windows_are_refused()
    {
        var a = Window(new TimeOnly(9, 0), new TimeOnly(12, 0), Check.Id);
        var b = Window(new TimeOnly(11, 0), new TimeOnly(13, 0), Check.Id);
        Should.Throw<QueueRuleException>(() => AgendaWindow.EnsureNoOverlap([a, b]));
        Should.NotThrow(() => AgendaWindow.EnsureNoOverlap([a, Window(new TimeOnly(12, 0), new TimeOnly(13, 0), Check.Id)]));
        Should.Throw<QueueRuleException>(() => Window(new TimeOnly(9, 0), new TimeOnly(10, 0)));
    }

    [Fact]
    public void Type_duration_is_between_5_and_240_minutes()
    {
        Should.Throw<QueueRuleException>(() => AppointmentType.Create(Visits, "X", null, 4, true, 0));
        Should.Throw<QueueRuleException>(() => AppointmentType.Create(Visits, "X", null, 241, true, 0));
    }

    [Fact]
    public void Booking_needs_a_visitor_or_a_guest_with_name_and_phone()
    {
        Should.Throw<QueueRuleException>(() => Appointment.Book(Cardio, Room, Utc(8, 0), null, "Mario Rossi", null, null, true, Early));
        var guest = Appointment.Book(Cardio, Room, Utc(8, 0), null, " Mario Rossi ", "333", null, true, Early);
        guest.GuestName.ShouldBe("Mario Rossi");
        guest.EndUtc.ShouldBe(Utc(8, 30));
        guest.Code.Length.ShouldBe(Appointment.CodeLength);
        guest.Code.ShouldNotContain("0");
        guest.Code.ShouldNotContain("O");
        var visitor = Appointment.Book(Cardio, Room, Utc(8, 0), Guid.NewGuid(), "ignored", "ignored", null, false, Early);
        visitor.GuestName.ShouldBeNull();
    }

    [Fact]
    public void Check_in_opens_early_minutes_before_and_closes_at_the_end()
    {
        var a = Appointment.Book(Cardio, Room, Utc(8, 0), Guid.NewGuid(), null, null, null, false, Early);
        Should.Throw<QueueRuleException>(() => a.CheckIn(Guid.NewGuid(), Utc(6, 59), 60)).Message.ShouldContain("60 minutes");
        Should.Throw<QueueRuleException>(() => a.CheckIn(Guid.NewGuid(), Utc(8, 30), 60));
        Guid ticket = Guid.NewGuid();
        a.CheckIn(ticket, Utc(7, 0), 60);
        a.Status.ShouldBe(AppointmentStatus.CheckedIn);
        a.TicketId.ShouldBe(ticket);
        Should.Throw<QueueRuleException>(() => a.CheckIn(Guid.NewGuid(), Utc(7, 10), 60));
    }

    [Fact]
    public void Visitors_cancel_up_to_the_hours_before_the_staff_until_the_start()
    {
        var a = Appointment.Book(Cardio, Room, Utc(10, 0), Guid.NewGuid(), null, null, null, false, Early);
        Should.Throw<QueueRuleException>(() => a.Cancel(Utc(8, 30), 2));
        a.Cancel(Utc(9, 59), 0);
        a.Status.ShouldBe(AppointmentStatus.Cancelled);
        a.MarkNoShow();
        a.Status.ShouldBe(AppointmentStatus.Cancelled);
    }

    [Fact]
    public void Forgetting_a_visitor_cancels_future_visits_and_keeps_past_ones_anonymous()
    {
        Guid visitor = Guid.NewGuid();
        var future = Appointment.Book(Cardio, Room, Utc(10, 0), visitor, null, null, null, false, Early);
        var past = Appointment.Book(Cardio, Room, Utc(8, 0), visitor, null, null, null, false, Early);
        past.MarkNoShow();
        future.ForgetVisitor(Utc(9, 0));
        past.ForgetVisitor(Utc(9, 0));
        future.Status.ShouldBe(AppointmentStatus.Cancelled);
        past.Status.ShouldBe(AppointmentStatus.NoShow);
        past.VisitorUserId.ShouldBeNull();
        past.GuestPhone.ShouldBeNull();
    }

    [Fact]
    public void An_appointment_ticket_is_called_only_by_its_room_and_keeps_the_slot_time()
    {
        DateTime slot = Utc(8, 0);
        var ticket = Ticket.Issue("acme", Visits.SiteId, Visits, Wednesday, 1, TicketPriority.Normal, TicketSource.Appointment,
            Utc(7, 40), Guid.NewGuid(), slot, 10, Room, Guid.NewGuid());
        ticket.CallableBy(Room).ShouldBeTrue();
        ticket.CallableBy(Guid.NewGuid()).ShouldBeFalse();
        ticket.ReferenceAtUtc.ShouldBe(slot);
        ticket.Transfer(Guid.NewGuid());
        ticket.CallableBy(Guid.NewGuid()).ShouldBeTrue();
    }

    [Fact]
    public void Codes_are_normalized_for_the_kiosk() => Appointment.NormalizeCode(" ab3-k7 m ").ShouldBe("AB3K7M");
}
