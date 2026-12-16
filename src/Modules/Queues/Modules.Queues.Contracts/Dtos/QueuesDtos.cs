namespace FSH.Modules.Queues.Contracts.Dtos;

public sealed record SiteDto(
    Guid Id,
    string Name,
    string? Address,
    string? City,
    double? Latitude,
    double? Longitude,
    string TimeZoneId,
    double? RemoteRadiusKm,
    bool IsActive,
    bool QrEnabled,
    string? QrCode);

/// <summary>A weekly window when a service hands out tickets, in site local time.</summary>
public sealed record ServiceHoursDto(DayOfWeek Day, TimeOnly Start, TimeOnly End);

public sealed record QueueServiceDto(
    Guid Id,
    Guid SiteId,
    string Code,
    string Name,
    string? Description,
    int AverageMinutes,
    bool AllowRemote,
    bool IsActive,
    int SortOrder,
    IReadOnlyList<ServiceHoursDto> Hours,
    bool AllowQr);

public sealed record CounterDto(
    Guid Id,
    Guid SiteId,
    string Name,
    CounterKind Kind,
    bool IsActive,
    bool IsOpen,
    int SortOrder,
    IReadOnlyList<Guid> ServiceIds);

public sealed record QueueSettingsDto(
    int PriorityBoostMinutes,
    int BookingGraceMinutes,
    int NearThreshold,
    int RetentionDays,
    int MaxBookingDaysAhead,
    int CancelHoursBefore,
    int CheckInEarlyMinutes,
    int CheckInRadiusMeters);

/// <summary>Wait position: people ahead in the same service and estimated minutes.</summary>
public sealed record TicketPositionDto(int Ahead, int EstimateMinutes);

/// <summary>A ticket as the desk sees it: never personal data, only whether the visitor gets pushes.</summary>
public sealed record StaffTicketDto(
    Guid Id,
    string Number,
    Guid ServiceId,
    string ServiceCode,
    TicketPriority Priority,
    TicketStatus Status,
    TicketSource Source,
    DateTime IssuedAtUtc,
    DateTime ReferenceAtUtc,
    DateTime? CalledAtUtc,
    Guid? CounterId,
    int RecallCount,
    bool HasApp,
    string? VisitorName,
    string? VisitorPhone,
    Guid? AppointmentId,
    DateTime? ScheduledAtUtc,
    Guid? AssignedCounterId);

public sealed record CounterBoardDto(CounterDto Counter, StaffTicketDto? Current, IReadOnlyList<StaffTicketDto> Waiting);

/// <summary>The ticket the kiosk prints or the app shows.</summary>
public sealed record PublicTicketDto(
    Guid Id,
    string Number,
    Guid SiteId,
    string SiteName,
    string ServiceName,
    TicketStatus Status,
    TicketPriority Priority,
    DateTime IssuedAtUtc,
    DateTime? CalledAtUtc,
    string? CounterName,
    CounterKind? CounterKind,
    TicketPositionDto? Position);

/// <summary>One call on a board: number and where to go.</summary>
public sealed record BoardCallDto(
    Guid TicketId,
    string Number,
    Guid CounterId,
    string CounterName,
    CounterKind CounterKind,
    DateTime CalledAtUtc,
    int RecallCount);

public sealed record BoardServiceDto(Guid Id, string Code, string Name, int Waiting);

/// <summary>Everything a waiting-room board shows; the TV app reloads it on every QueueChanged.</summary>
/// <remarks><c>UtcOffsetMinutes</c>: site local time = UTC + offset (DST included, as of now); boards never trust the TV clock or zone.</remarks>
public sealed record BoardStateDto(
    Guid SiteId,
    string SiteName,
    string BoardName,
    IReadOnlyList<BoardCallDto> Current,
    IReadOnlyList<BoardCallDto> Recent,
    IReadOnlyList<BoardServiceDto> Services,
    DeviceSettingsDto Settings,
    DateTime ServerTimeUtc,
    int UtcOffsetMinutes);

/// <summary>Board/kiosk options set by the staff.</summary>
public sealed record DeviceSettingsDto(
    bool VoiceEnabled,
    string VoiceLanguage,
    bool ChimeEnabled,
    int VoiceRepeat,
    IReadOnlyList<Guid> CounterIds,
    IReadOnlyList<Guid> ServiceIds);

public sealed record DeviceDto(
    Guid Id,
    DeviceKind Kind,
    string Name,
    Guid SiteId,
    string SiteName,
    DeviceSettingsDto Settings,
    DateTime PairedAtUtc,
    DateTime? LastSeenUtc);

/// <summary>Returned once to a new device: the code to show on screen and its secret token.</summary>
public sealed record DeviceRegistrationDto(Guid DeviceId, string PairingCode, string Token);

/// <summary>What an unpaired device polls: still waiting, or paired (with its kind and site).</summary>
public sealed record DeviceStatusDto(bool Paired, string? PairingCode, DeviceKind? Kind, Guid? SiteId, string? Name);

public sealed record ServiceStatsDto(
    Guid ServiceId,
    string Code,
    string Name,
    int Issued,
    int Served,
    int NoShow,
    int Cancelled,
    int WaitingNow,
    double? AverageWaitMinutes,
    double? MaxWaitMinutes,
    double? AverageServiceMinutes);

public sealed record HourlyLoadDto(int Hour, int Issued);

public sealed record QueueStatsDto(IReadOnlyList<ServiceStatsDto> Services, IReadOnlyList<HourlyLoadDto> Hourly);

/// <summary>A site in the visitor app: company, distance is computed on the phone.</summary>
public sealed record VisitorSiteDto(
    Guid Id,
    string CompanyId,
    string CompanyName,
    string Name,
    string? Address,
    string? City,
    double? Latitude,
    double? Longitude,
    double? RemoteRadiusKm,
    IReadOnlyList<VisitorServiceDto> Services);

public sealed record VisitorServiceDto(Guid Id, string Code, string Name, string? Description, int Waiting, bool OpenNow, bool AllowRemote);

/// <summary>Web page of a site's QR code: the services that give numbers from the page.</summary>
public sealed record WebSiteDto(string CompanyName, string SiteName, string? Address, string? City, IReadOnlyList<WebServiceDto> Services);

public sealed record WebServiceDto(Guid Id, string Code, string Name, string? Description, bool OpenNow);

/// <summary>
/// A number taken from the QR page, as the phone sees it: no personal data, only what the waiting
/// room shows. <c>RecallCount</c> changes on every recall, so the page alerts again.
/// </summary>
public sealed record WebTicketDto(
    string Number,
    string SiteName,
    string ServiceName,
    TicketStatus Status,
    TicketPriority Priority,
    DateTime IssuedAtUtc,
    DateTime? CalledAtUtc,
    string? CounterName,
    CounterKind? CounterKind,
    int RecallCount);

/// <summary>The new number and the secret key the page keeps to follow it (shown once, only its hash is stored).</summary>
public sealed record WebTicketIssuedDto(string Key, WebTicketDto Ticket);

/// <summary>Result of the doctor's call: who was closed, who was called (null = nobody waits).</summary>
public sealed record CounterCallDto(StaffTicketDto? Completed, StaffTicketDto? Called);

public sealed record CounterButtonDto(
    Guid Id,
    string Name,
    Guid SiteId,
    string SiteName,
    Guid CounterId,
    string CounterName,
    DateTime CreatedAtUtc,
    DateTime? LastPressedAtUtc);

/// <summary>The button and its secret, shown once: the URLs are .../buttons/{Token}/next and /recall.</summary>
public sealed record CounterButtonSecretDto(CounterButtonDto Button, string Token);

/// <summary>
/// What a press did: Called (Number = the called ticket), Empty (nobody waits), Recalled, Nothing
/// (recall with nobody called), Ignored (too close to the previous press).
/// </summary>
public sealed record ButtonPressDto(string Result, string? Number, string CounterName);
