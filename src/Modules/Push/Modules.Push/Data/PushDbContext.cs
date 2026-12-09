using Finbuckle.MultiTenant.Abstractions;
using FSH.Framework.Persistence.Context;
using FSH.Framework.Shared.Multitenancy;
using FSH.Framework.Shared.Persistence;
using FSH.Modules.Push.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;

namespace FSH.Modules.Push.Data;

/// <summary>Players' devices and push preferences: platform data (players tenant), always in the shared database.</summary>
public sealed class PushDbContext : BaseDbContext
{
    public const string Schema = "push";

    public PushDbContext(
        IMultiTenantContextAccessor<AppTenantInfo> multiTenantContextAccessor,
        DbContextOptions<PushDbContext> options,
        IOptions<DatabaseOptions> settings,
        IHostEnvironment environment) : base(multiTenantContextAccessor, options, settings, environment) { }

    public DbSet<PushDevice> Devices => Set<PushDevice>();
    public DbSet<PushPreferences> Preferences => Set<PushPreferences>();

    /// <summary>Deliberately NOT calling base: shared data, always in the host's shared database.</summary>
    protected override void OnConfiguring(DbContextOptionsBuilder optionsBuilder)
    {
        ArgumentNullException.ThrowIfNull(optionsBuilder);
    }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        ArgumentNullException.ThrowIfNull(modelBuilder);
        modelBuilder.HasDefaultSchema(Schema);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(PushDbContext).Assembly);
        base.OnModelCreating(modelBuilder);
    }
}

public sealed class PushDeviceConfiguration : IEntityTypeConfiguration<PushDevice>
{
    public void Configure(EntityTypeBuilder<PushDevice> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Devices");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Token).HasMaxLength(PushDevice.MaxTokenLength).IsRequired();
        builder.HasIndex(x => x.Token).IsUnique();
        builder.HasIndex(x => x.PlayerId);
        builder.Property(x => x.Platform).HasMaxLength(16);
        builder.Property(x => x.Language).HasMaxLength(8);
        builder.Ignore(x => x.DomainEvents);
    }
}

public sealed class PushPreferencesConfiguration : IEntityTypeConfiguration<PushPreferences>
{
    public void Configure(EntityTypeBuilder<PushPreferences> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Preferences");
        builder.HasKey(x => x.Id);
        builder.HasIndex(x => x.PlayerId).IsUnique();
        builder.Ignore(x => x.DomainEvents);
    }
}
