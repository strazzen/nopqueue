using FSH.Framework.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace FSH.Modules.Visitors.Data;

/// <summary>Runs for every tenant, but the tables are shared: the first tenant applies the migrations.</summary>
public sealed partial class VisitorsDbInitializer(VisitorsDbContext dbContext, ILogger<VisitorsDbInitializer> logger) : IDbInitializer
{
    public async Task MigrateAsync(CancellationToken cancellationToken)
    {
        if ((await dbContext.Database.GetPendingMigrationsAsync(cancellationToken).ConfigureAwait(false)).Any())
        {
            await dbContext.Database.MigrateAsync(cancellationToken).ConfigureAwait(false);
            LogMigrated(logger);
        }
    }

    /// <summary>Visitors register themselves: nothing to seed.</summary>
    public Task SeedAsync(CancellationToken cancellationToken) => Task.CompletedTask;

    [LoggerMessage(Level = LogLevel.Information, Message = "[Visitors] applied migrations")]
    private static partial void LogMigrated(ILogger logger);
}
