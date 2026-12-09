using Finbuckle.MultiTenant.Abstractions;
using FSH.Framework.Shared.Persistence;
using FSH.Framework.Persistence.Context;
using FSH.Framework.Shared.Multitenancy;
using FSH.Modules.Visitors.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;

namespace FSH.Modules.Visitors.Data;

/// <summary>Platform data (IGlobalEntity): every query filters explicitly by the visitor or the company.</summary>
public sealed class VisitorsDbContext : BaseDbContext
{
    public const string Schema = "visitors";

    public VisitorsDbContext(
        IMultiTenantContextAccessor<AppTenantInfo> multiTenantContextAccessor,
        DbContextOptions<VisitorsDbContext> options,
        IOptions<DatabaseOptions> settings,
        IHostEnvironment environment) : base(multiTenantContextAccessor, options, settings, environment) { }

    public DbSet<VisitorProfile> Profiles => Set<VisitorProfile>();
    public DbSet<CompanyLink> CompanyLinks => Set<CompanyLink>();

    /// <summary>Deliberately NOT calling base: shared data always lives in the host's database.</summary>
    protected override void OnConfiguring(DbContextOptionsBuilder optionsBuilder)
    {
        ArgumentNullException.ThrowIfNull(optionsBuilder);
    }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        ArgumentNullException.ThrowIfNull(modelBuilder);
        modelBuilder.HasDefaultSchema(Schema);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(VisitorsDbContext).Assembly);
        base.OnModelCreating(modelBuilder);
    }
}
