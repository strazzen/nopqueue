using FSH.Modules.Queues.Data;
using FSH.Modules.Visitors.Contracts;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Services;

/// <summary>A visitor deleting the account: the tickets stay for the statistics, without the visitor (like a kiosk ticket).</summary>
/// <remarks>Appointments: future ones are cancelled (the slot frees up), past ones stay anonymous.</remarks>
public sealed class QueuesVisitorEraser(QueuesDbContext db, TimeProvider clock) : IVisitorDataEraser
{
    public async Task EraseAsync(Guid visitorUserId, CancellationToken cancellationToken = default)
    {
        await db.Tickets.Where(t => t.VisitorUserId == visitorUserId)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.VisitorUserId, (Guid?)null), cancellationToken).ConfigureAwait(false);
        DateTime now = clock.GetUtcNow().UtcDateTime;
        List<Domain.Appointment> appointments = await db.Appointments.Where(a => a.VisitorUserId == visitorUserId)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        appointments.ForEach(a => a.ForgetVisitor(now));
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
    }
}
