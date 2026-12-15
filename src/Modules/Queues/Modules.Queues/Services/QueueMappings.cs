using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Visitors.Contracts.Dtos;

namespace FSH.Modules.Queues.Services;

internal static class QueueMappings
{
    public static SiteDto ToDto(this Site s) =>
        new(s.Id, s.Name, s.Address, s.City, s.Latitude, s.Longitude, s.TimeZoneId, s.RemoteRadiusKm, s.IsActive,
            s.QrEnabled, s.QrCode);

    public static QueueServiceDto ToDto(this QueueService s) =>
        new(s.Id, s.SiteId, s.Code, s.Name, s.Description, s.AverageMinutes, s.AllowRemote, s.IsActive, s.SortOrder,
            s.Hours.OrderBy(h => h.Day == DayOfWeek.Sunday ? 7 : (int)h.Day).ThenBy(h => h.Start)
                .Select(h => new ServiceHoursDto(h.Day, h.Start, h.End)).ToList(), s.AllowQr);

    public static CounterDto ToDto(this Counter c) =>
        new(c.Id, c.SiteId, c.Name, c.Kind, c.IsActive, c.IsOpen, c.SortOrder, c.ServiceIds);

    public static QueueSettingsDto ToDto(this QueueSettings s) =>
        new(s.PriorityBoostMinutes, s.BookingGraceMinutes, s.NearThreshold, s.RetentionDays,
            s.MaxBookingDaysAhead, s.CancelHoursBefore, s.CheckInEarlyMinutes, s.CheckInRadiusMeters);

    public static DeviceDto ToDto(this Device d, string siteName) =>
        new(d.Id, d.Kind, d.Name ?? string.Empty, d.SiteId ?? Guid.Empty, siteName, d.Settings, d.PairedAtUtc ?? d.CreatedAtUtc, d.LastSeenUtc);

    public static StaffTicketDto ToStaffDto(this Ticket t, string serviceCode, IReadOnlyDictionary<Guid, VisitorCardDto> visitors)
    {
        VisitorCardDto? visitor = t.VisitorUserId is { } id ? visitors.GetValueOrDefault(id) : null;
        return new(t.Id, t.Number, t.ServiceId, serviceCode, t.Priority, t.Status, t.Source, t.IssuedAtUtc, t.ReferenceAtUtc,
            t.CalledAtUtc, t.CounterId, t.RecallCount, t.VisitorUserId is not null,
            visitor is null ? null : $"{visitor.FirstName} {visitor.LastName}", visitor?.Phone,
            t.AppointmentId, t.ScheduledAtUtc, t.AssignedCounterId);
    }
}
