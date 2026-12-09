using FSH.Modules.Push.Contracts.Dtos;
using FSH.Modules.Push.Contracts.v1;
using FSH.Modules.Push.Data;
using FSH.Modules.Push.Domain;
using FSH.Modules.Push.Services;
using FSH.Framework.Jobs.Services;
using Mediator;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Push.Features.v1.SendPush;

public sealed class SendPushCommandHandler(IJobService jobs)
    : ICommandHandler<SendPushCommand, Unit>
{
    public async ValueTask<Unit> Handle(SendPushCommand request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        await Task.CompletedTask.ConfigureAwait(false);
        if (request.PlayerIds.Count == 0) return Unit.Value;
        var dispatch = new PushDispatch(
            request.PlayerIds.Distinct().ToList(),
            request.Category,
            request.Template,
            request.Args.ToDictionary(kv => kv.Key, kv => kv.Value),
            request.Data.ToDictionary(kv => kv.Key, kv => kv.Value));
        // In the background: the caller (a message, a booking) never waits for Firebase or fails for it.
        jobs.Enqueue<PushDispatchJob>(job => job.SendAsync(dispatch, CancellationToken.None));
        return Unit.Value;
    }
}
