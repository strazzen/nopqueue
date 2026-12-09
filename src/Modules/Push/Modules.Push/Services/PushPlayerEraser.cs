using FSH.Modules.Visitors.Contracts;
using FSH.Modules.Push.Data;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Push.Services;

/// <summary>A visitor deleting the account: devices and preferences go.</summary>
public sealed class PushPlayerEraser(PushDbContext dbContext) : IVisitorDataEraser
{
    public async Task EraseAsync(Guid visitorUserId, CancellationToken cancellationToken = default)
    {
        dbContext.Devices.RemoveRange(await dbContext.Devices
            .Where(d => d.PlayerId == visitorUserId)
            .ToListAsync(cancellationToken).ConfigureAwait(false));
        dbContext.Preferences.RemoveRange(await dbContext.Preferences
            .Where(p => p.PlayerId == visitorUserId)
            .ToListAsync(cancellationToken).ConfigureAwait(false));
        await dbContext.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
    }
}
