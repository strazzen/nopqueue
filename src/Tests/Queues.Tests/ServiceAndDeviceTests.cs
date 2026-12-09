using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;

namespace Queues.Tests;

public sealed class ServiceAndDeviceTests
{
    [Fact]
    public void Service_is_open_only_inside_its_windows()
    {
        var service = QueueService.Create("acme", Guid.NewGuid(), "A", "Anagrafe", null, 10, true, 0);
        service.SetHours([
            (DayOfWeek.Monday, new TimeOnly(8, 30), new TimeOnly(12, 30)),
            (DayOfWeek.Monday, new TimeOnly(14, 0), new TimeOnly(16, 0)),
        ]);
        DateTime monday = new(2026, 12, 7, 0, 0, 0, DateTimeKind.Unspecified); // a Monday
        service.IsOpenAt(monday.AddHours(9)).ShouldBeTrue();
        service.IsOpenAt(monday.AddHours(13)).ShouldBeFalse();
        service.IsOpenAt(monday.AddHours(16)).ShouldBeFalse();
        service.IsOpenAt(monday.AddDays(1).AddHours(9)).ShouldBeFalse();
    }

    [Fact]
    public void Overlapping_windows_are_refused()
    {
        var service = QueueService.Create("acme", Guid.NewGuid(), "A", "Anagrafe", null, 10, true, 0);
        Should.Throw<QueueRuleException>(() => service.SetHours([
            (DayOfWeek.Friday, new TimeOnly(8, 0), new TimeOnly(12, 0)),
            (DayOfWeek.Friday, new TimeOnly(11, 0), new TimeOnly(13, 0)),
        ]));
    }

    [Fact]
    public void Device_registers_with_a_readable_code_and_a_hashed_token()
    {
        DateTime now = new(2026, 12, 7, 9, 0, 0, DateTimeKind.Utc);
        (Device device, string token) = Device.Register(DeviceKind.Board, now);
        device.PairingCode!.Length.ShouldBe(Device.PairingCodeLength);
        device.PairingCode.ShouldNotContain("0");
        device.PairingCode.ShouldNotContain("O");
        device.PairingCode.ShouldNotContain("1");
        device.PairingCode.ShouldNotContain("I");
        device.TokenHash.ShouldBe(Device.HashToken(token));
        device.TokenHash.ShouldNotBe(token);
        device.CanBePaired(now.AddHours(23)).ShouldBeTrue();
        device.CanBePaired(now.AddHours(25)).ShouldBeFalse();
    }

    [Fact]
    public void Paired_device_keeps_its_settings_and_revoke_unpairs()
    {
        DateTime now = new(2026, 12, 7, 9, 0, 0, DateTimeKind.Utc);
        (Device device, _) = Device.Register(DeviceKind.Board, now);
        var settings = new DeviceSettingsDto(true, "it-IT", true, 2, [Guid.NewGuid()], []);
        device.Pair("acme", Guid.NewGuid(), "Sala attesa", settings, now);
        device.IsPaired.ShouldBeTrue();
        device.PairingCode.ShouldBeNull();
        device.Settings.VoiceRepeat.ShouldBe(2);
        device.Revoke(now);
        device.IsPaired.ShouldBeFalse();
    }

    [Fact]
    public void Distance_between_two_points_in_km()
    {
        // Cassino → Roma Termini, about 120 km in a straight line.
        QueueClock.DistanceKm(41.4917, 13.8314, 41.9010, 12.5018).ShouldBeInRange(110, 125);
    }
}
