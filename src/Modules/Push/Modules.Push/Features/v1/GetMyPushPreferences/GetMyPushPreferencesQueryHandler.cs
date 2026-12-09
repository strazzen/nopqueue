using FSH.Modules.Push.Contracts.Dtos;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Data;
using FSH.Modules.Push.Domain;
using FSH.Modules.Push.Services;
using FSH.Framework.Jobs.Services;
using Mediator;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Push.Features.v1.GetMyPushPreferences;

public sealed class GetMyPushPreferencesQueryHandler(PushDbContext dbContext, PushAccess access)
    : IQueryHandler<GetMyPushPreferencesQuery, PushPreferencesDto>
{
    public async ValueTask<PushPreferencesDto> Handle(GetMyPushPreferencesQuery request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        Guid me = await access.RequirePlayerIdAsync(cancellationToken).ConfigureAwait(false);
        PushPreferences? p = await dbContext.Preferences.AsNoTracking()
            .FirstOrDefaultAsync(x => x.PlayerId == me, cancellationToken).ConfigureAwait(false);
        return p is null
            ? new PushPreferencesDto(true, true, true, true)
            : new PushPreferencesDto(p.Messages, p.Announcements, p.Matches, p.Reminders, p.Documents);
    }
}
