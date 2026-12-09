using FSH.Modules.Queues.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Queues.Contracts.v1;

// Company staff: sites, services, opening hours, counters, rules.

public sealed record ListSitesQuery : IQuery<IReadOnlyList<SiteDto>>;

public sealed record CreateSiteCommand(
    string Name, string? Address, string? City, double? Latitude, double? Longitude,
    string TimeZoneId, double? RemoteRadiusKm) : ICommand<Guid>;

public sealed record UpdateSiteCommand(
    Guid SiteId, string Name, string? Address, string? City, double? Latitude, double? Longitude,
    string TimeZoneId, double? RemoteRadiusKm, bool IsActive) : ICommand<Unit>;

public sealed record ListServicesQuery(Guid SiteId) : IQuery<IReadOnlyList<QueueServiceDto>>;

public sealed record CreateServiceCommand(
    Guid SiteId, string Code, string Name, string? Description, int AverageMinutes, bool AllowRemote, int SortOrder) : ICommand<Guid>;

public sealed record UpdateServiceCommand(
    Guid ServiceId, string Code, string Name, string? Description, int AverageMinutes, bool AllowRemote, int SortOrder, bool IsActive) : ICommand<Unit>;

/// <summary>Replaces the weekly ticket windows of a service (empty = never issues).</summary>
public sealed record SetServiceHoursCommand(Guid ServiceId, IReadOnlyList<ServiceHoursDto> Hours) : ICommand<Unit>;

public sealed record ListCountersQuery(Guid SiteId) : IQuery<IReadOnlyList<CounterDto>>;

public sealed record CreateCounterCommand(Guid SiteId, string Name, CounterKind Kind, int SortOrder, IReadOnlyList<Guid> ServiceIds) : ICommand<Guid>;

public sealed record UpdateCounterCommand(Guid CounterId, string Name, CounterKind Kind, int SortOrder, bool IsActive, IReadOnlyList<Guid> ServiceIds) : ICommand<Unit>;

public sealed record GetQueueSettingsQuery : IQuery<QueueSettingsDto>;

public sealed record UpdateQueueSettingsCommand(
    int PriorityBoostMinutes, int BookingGraceMinutes, int NearThreshold, int RetentionDays,
    int MaxBookingDaysAhead, int CancelHoursBefore, int CheckInEarlyMinutes, int CheckInRadiusMeters) : ICommand<Unit>;
