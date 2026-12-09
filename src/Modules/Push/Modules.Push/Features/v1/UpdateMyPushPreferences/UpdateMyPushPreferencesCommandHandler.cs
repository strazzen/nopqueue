using FSH.Modules.Push.Contracts.Dtos;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Data;
using FSH.Modules.Push.Domain;
using FSH.Modules.Push.Services;
using FSH.Framework.Jobs.Services;
using Mediator;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Push.Features.v1.UpdateMyPushPreferences;

public sealed class UpdateMyPushPreferencesCommandHandler(PushDbContext dbContext, PushAccess access)
    : ICommandHandler<UpdateMyPushPreferencesCommand, Unit>
{
    public async ValueTask<Unit> Handle(UpdateMyPushPreferencesCommand request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        Guid me = await access.RequirePlayerIdAsync(cancellationToken).ConfigureAwait(false);
        // Two quick toggles may both create the row: the second attempt updates the one that won.
        const int MaxAttempts = 2;
        for (int attempt = 1; attempt <= MaxAttempts; attempt++)
        {
            PushPreferences? p = await dbContext.Preferences
                .FirstOrDefaultAsync(x => x.PlayerId == me, cancellationToken).ConfigureAwait(false);
            if (p is null)
            {
                p = PushPreferences.Create(me);
                dbContext.Preferences.Add(p);
            }
            p.Update(request.Messages, request.Announcements, request.Matches, request.Reminders, request.Documents);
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
