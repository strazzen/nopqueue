using FSH.Framework.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace FSH.Modules.Queues.Data;

public sealed partial class QueuesDbInitializer(
    QueuesDbContext dbContext,
    ILogger<QueuesDbInitializer> logger) : IDbInitializer
{
    /// <summary>
    /// Runs for every tenant like the other modules, but the tables are shared: the first tenant
    /// applies the migrations, the following ones find nothing pending.
    /// </summary>
    public async Task MigrateAsync(CancellationToken cancellationToken)
    {
        if ((await dbContext.Database.GetPendingMigrationsAsync(cancellationToken).ConfigureAwait(false)).Any())
        {
            await dbContext.Database.MigrateAsync(cancellationToken).ConfigureAwait(false);
            LogMigrated(logger);
        }
    }

    /// <summary>Sites, services and counters are created by each company; settings on first use.</summary>
    public Task SeedAsync(CancellationToken cancellationToken) => Task.CompletedTask;

    [LoggerMessage(Level = LogLevel.Information, Message = "[Queues] applied migrations")]
    private static partial void LogMigrated(ILogger logger);
}
