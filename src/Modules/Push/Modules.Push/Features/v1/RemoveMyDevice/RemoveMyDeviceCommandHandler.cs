using FSH.Modules.Push.Contracts.Dtos;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Data;
using FSH.Modules.Push.Domain;
using FSH.Modules.Push.Services;
using FSH.Framework.Jobs.Services;
using Mediator;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Push.Features.v1.RemoveMyDevice;

public sealed class RemoveMyDeviceCommandHandler(PushDbContext dbContext, PushAccess access)
    : ICommandHandler<RemoveMyDeviceCommand, Unit>
{
    public async ValueTask<Unit> Handle(RemoveMyDeviceCommand request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        Guid me = await access.RequirePlayerIdAsync(cancellationToken).ConfigureAwait(false);
        PushDevice? device = await dbContext.Devices
            .FirstOrDefaultAsync(d => d.Token == request.Token && d.PlayerId == me, cancellationToken).ConfigureAwait(false);
        if (device is not null)
        {
            dbContext.Devices.Remove(device);
            await dbContext.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        }
        return Unit.Value;
    }
}
