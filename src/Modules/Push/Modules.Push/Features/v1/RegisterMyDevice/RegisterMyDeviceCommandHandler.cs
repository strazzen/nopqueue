using FSH.Modules.Push.Contracts.Dtos;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Data;
using FSH.Modules.Push.Domain;
using FSH.Modules.Push.Services;
using FSH.Framework.Jobs.Services;
using Mediator;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Push.Features.v1.RegisterMyDevice;

public sealed class RegisterMyDeviceCommandHandler(PushDbContext dbContext, PushAccess access)
    : ICommandHandler<RegisterMyDeviceCommand, Unit>
{
    public async ValueTask<Unit> Handle(RegisterMyDeviceCommand request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        Guid me = await access.RequirePlayerIdAsync(cancellationToken).ConfigureAwait(false);
        // The app may register the same token twice at once (start-up, token refresh): on a duplicate the
        // other request created the row, so the second attempt updates it.
        const int MaxAttempts = 2;
        for (int attempt = 1; attempt <= MaxAttempts; attempt++)
        {
            PushDevice? device = await dbContext.Devices
                .FirstOrDefaultAsync(d => d.Token == request.Token, cancellationToken).ConfigureAwait(false);
            if (device is null) dbContext.Devices.Add(PushDevice.Create(me, request.Token, request.Platform, request.Language));
            else device.Refresh(me, request.Platform, request.Language);
            try
            {
                await dbContext.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
                return Unit.Value;
            }
            catch (DbUpdateException) when (attempt < MaxAttempts)
            {
                dbContext.ChangeTracker.Clear();
            }
        }
        return Unit.Value;
    }
}
