using FSH.Framework.Core.Exceptions;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Services;

/// <summary>Resolves a device from its token (header <c>X-Device-Token</c>).</summary>
public sealed class DeviceAuth(QueuesDbContext db, TimeProvider clock)
{
    public const string HeaderName = "X-Device-Token";

    /// <summary>The device of the token, paired or not; 401 for an unknown or revoked token.</summary>
    public async Task<Device> RequireDeviceAsync(string? token, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(token)) throw new UnauthorizedException("Device token missing.");
        string hash = Device.HashToken(token);
        Device? device = await db.Devices.FirstOrDefaultAsync(d => d.TokenHash == hash, ct).ConfigureAwait(false);
        if (device is null || device.RevokedAtUtc is not null) throw new UnauthorizedException("Unknown or revoked device.");
        device.Seen(clock.GetUtcNow().UtcDateTime);
        return device;
    }

    /// <summary>A paired device of the given kind; 409 while still waiting to be paired.</summary>
    public async Task<Device> RequirePairedAsync(string? token, DeviceKind kind, CancellationToken ct)
    {
        Device device = await RequireDeviceAsync(token, ct).ConfigureAwait(false);
        if (!device.IsPaired) throw new QueueRuleException("The device is not paired yet.");
        if (device.Kind != kind) throw new ForbiddenException($"This endpoint is for {kind} devices.");
        await db.SaveChangesAsync(ct).ConfigureAwait(false); // last seen
        return device;
    }
}
