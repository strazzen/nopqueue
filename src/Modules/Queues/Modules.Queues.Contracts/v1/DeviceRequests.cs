using FSH.Modules.Queues.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Queues.Contracts.v1;

// Devices (boards, kiosks): the device calls with its token, the company staff pairs and manages.

/// <summary>A new device asks for a pairing code (anonymous, rate limited).</summary>
public sealed record RegisterDeviceCommand(DeviceKind Kind) : ICommand<DeviceRegistrationDto>;

public sealed record GetDeviceStatusQuery(string Token) : IQuery<DeviceStatusDto>;

public sealed record GetBoardStateQuery(string Token) : IQuery<BoardStateDto>;

public sealed record PairDeviceCommand(string PairingCode, Guid SiteId, string Name, DeviceSettingsDto Settings) : ICommand<Guid>;

public sealed record ListDevicesQuery : IQuery<IReadOnlyList<DeviceDto>>;

public sealed record UpdateDeviceCommand(Guid DeviceId, string Name, DeviceSettingsDto Settings) : ICommand<Unit>;

public sealed record RevokeDeviceCommand(Guid DeviceId) : ICommand<Unit>;

/// <summary>Kiosk: the services it can issue now.</summary>
public sealed record GetKioskServicesQuery(string Token) : IQuery<IReadOnlyList<VisitorServiceDto>>;

/// <summary>Kiosk: an anonymous ticket (normal or priority; urgent only from the desk).</summary>
public sealed record IssueKioskTicketCommand(string Token, Guid ServiceId, TicketPriority Priority) : ICommand<PublicTicketDto>;
