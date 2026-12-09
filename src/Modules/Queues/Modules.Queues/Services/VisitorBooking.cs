using FSH.Framework.Core.Exceptions;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Services;

/// <summary>What a visitor may book from the app: active, bookable types of active companies, within the booking horizon.</summary>
public sealed class VisitorBooking(QueuesDbContext db, QueueEngine engine, CompanyDirectory companies)
{
    public async Task<(AppointmentType Type, bool WithinRange)> RequireBookableAsync(Guid typeId, DateOnly? day, CancellationToken ct)
    {
        AppointmentType? type = await db.AppointmentTypes.AsNoTracking()
            .FirstOrDefaultAsync(t => t.Id == typeId && t.IsActive && t.BookableByVisitors, ct).ConfigureAwait(false);
        Dictionary<string, string> names = await companies.ActiveCompaniesAsync().ConfigureAwait(false);
        if (type is null || !names.ContainsKey(type.TenantId)) throw new NotFoundException("Appointment type not found.");
        if (day is not DateOnly wanted) return (type, true);

        Site site = await engine.RequireSiteAsync(type.TenantId, type.SiteId, ct).ConfigureAwait(false);
        QueueSettings settings = await engine.GetSettingsAsync(type.TenantId, ct).ConfigureAwait(false);
        DateOnly today = QueueClock.LocalDay(engine.UtcNow, site.TimeZoneId);
        return (type, wanted >= today && wanted <= today.AddDays(settings.MaxBookingDaysAhead));
    }
}
