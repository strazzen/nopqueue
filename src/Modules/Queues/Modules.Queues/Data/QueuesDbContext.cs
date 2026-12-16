using Finbuckle.MultiTenant.Abstractions;
using FSH.Framework.Persistence.Context;
using FSH.Framework.Shared.Multitenancy;
using FSH.Framework.Shared.Persistence;
using FSH.Modules.Queues.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;

namespace FSH.Modules.Queues.Data;

/// <summary>
/// Queues of every company in one place: visitors take tickets at sites of any company and boards
/// are paired before they belong to one. All entities are <c>IGlobalEntity</c>, so there is no
/// automatic tenant filter — every query filters explicitly by tenant (see <c>QueuesAccess</c>).
/// </summary>
public sealed class QueuesDbContext : BaseDbContext
{
    public const string Schema = "queues";

    public QueuesDbContext(
        IMultiTenantContextAccessor<AppTenantInfo> multiTenantContextAccessor,
        DbContextOptions<QueuesDbContext> options,
        IOptions<DatabaseOptions> settings,
        IHostEnvironment environment) : base(multiTenantContextAccessor, options, settings, environment) { }

    public DbSet<Site> Sites => Set<Site>();
    public DbSet<QueueService> Services => Set<QueueService>();
    public DbSet<Counter> Counters => Set<Counter>();
    public DbSet<Ticket> Tickets => Set<Ticket>();
    public DbSet<QueueSettings> Settings => Set<QueueSettings>();
    public DbSet<Device> Devices => Set<Device>();
    public DbSet<CounterButton> CounterButtons => Set<CounterButton>();
    public DbSet<AppointmentType> AppointmentTypes => Set<AppointmentType>();
    public DbSet<AgendaWindow> AgendaWindows => Set<AgendaWindow>();
    public DbSet<AgendaBlock> AgendaBlocks => Set<AgendaBlock>();
    public DbSet<Appointment> Appointments => Set<Appointment>();

    /// <summary>
    /// Deliberately NOT calling base: this data is shared across tenants and must always live in the
    /// host's shared database, whatever tenant the request runs under (as Members in Klubo).
    /// </summary>
    protected override void OnConfiguring(DbContextOptionsBuilder optionsBuilder)
    {
        ArgumentNullException.ThrowIfNull(optionsBuilder);
    }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        ArgumentNullException.ThrowIfNull(modelBuilder);
        modelBuilder.HasDefaultSchema(Schema);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(QueuesDbContext).Assembly);
        base.OnModelCreating(modelBuilder);
    }
}
