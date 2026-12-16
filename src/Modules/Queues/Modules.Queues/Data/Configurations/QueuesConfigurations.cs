using FSH.Modules.Queues.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace FSH.Modules.Queues.Data.Configurations;

public sealed class SiteConfiguration : IEntityTypeConfiguration<Site>
{
    public void Configure(EntityTypeBuilder<Site> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Sites");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(Site.MaxNameLength);
        builder.Property(x => x.Address).HasMaxLength(Site.MaxAddressLength);
        builder.Property(x => x.City).HasMaxLength(Site.MaxCityLength);
        builder.Property(x => x.TimeZoneId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.QrCode).HasMaxLength(Site.QrCodeLength);
        builder.HasIndex(x => x.TenantId);
        builder.HasIndex(x => x.QrCode).IsUnique().HasFilter("\"QrCode\" IS NOT NULL");
    }
}

public sealed class QueueServiceConfiguration : IEntityTypeConfiguration<QueueService>
{
    public void Configure(EntityTypeBuilder<QueueService> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Services");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Code).IsRequired().HasMaxLength(QueueService.MaxCodeLength);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(QueueService.MaxNameLength);
        builder.Property(x => x.Description).HasMaxLength(QueueService.MaxDescriptionLength);
        // The letter identifies the service on tickets and boards of the site.
        builder.HasIndex(x => new { x.SiteId, x.Code }).IsUnique();
        builder.HasMany(x => x.Hours).WithOne().HasForeignKey(h => h.ServiceId).OnDelete(DeleteBehavior.Cascade);
        builder.Navigation(x => x.Hours).AutoInclude();
    }
}

public sealed class ServiceHoursConfiguration : IEntityTypeConfiguration<ServiceHours>
{
    public void Configure(EntityTypeBuilder<ServiceHours> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("ServiceHours");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.Day).HasConversion<int>();
    }
}

public sealed class CounterConfiguration : IEntityTypeConfiguration<Counter>
{
    public void Configure(EntityTypeBuilder<Counter> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Counters");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(Counter.MaxNameLength);
        builder.Property(x => x.Kind).HasConversion<int>();
        builder.HasIndex(x => new { x.SiteId, x.Name }).IsUnique();
        builder.Ignore(x => x.ServiceIds);
        builder.HasMany(x => x.Services).WithOne().HasForeignKey(s => s.CounterId).OnDelete(DeleteBehavior.Cascade);
        builder.Navigation(x => x.Services).AutoInclude();
    }
}

public sealed class CounterServiceConfiguration : IEntityTypeConfiguration<CounterService>
{
    public void Configure(EntityTypeBuilder<CounterService> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("CounterServices");
        builder.HasKey(x => new { x.CounterId, x.ServiceId });
        builder.HasIndex(x => x.ServiceId);
    }
}

public sealed class TicketConfiguration : IEntityTypeConfiguration<Ticket>
{
    public void Configure(EntityTypeBuilder<Ticket> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Tickets");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Number).IsRequired().HasMaxLength(8);
        builder.Property(x => x.Priority).HasConversion<int>();
        builder.Property(x => x.Status).HasConversion<int>();
        builder.Property(x => x.Source).HasConversion<int>();
        builder.Property(x => x.Version).IsRowVersion();

        // Numbering: one sequence per issuing service and local day (a concurrent issue retries).
        builder.HasIndex(x => new { x.IssuedServiceId, x.Day, x.Sequence }).IsUnique();
        // A counter has at most one visitor called or being served.
        builder.HasIndex(x => x.CounterId)
            .IsUnique()
            .HasFilter("\"Status\" IN (1, 2)")
            .HasDatabaseName("UX_Tickets_ActivePerCounter");
        builder.HasIndex(x => new { x.SiteId, x.Status, x.ServiceId });
        builder.HasIndex(x => new { x.SiteId, x.Day });
        builder.HasIndex(x => new { x.VisitorUserId, x.Status });
        builder.HasIndex(x => x.AppointmentId).IsUnique().HasFilter("\"AppointmentId\" IS NOT NULL");
        builder.Property(x => x.WebKeyHash).HasMaxLength(64);
        builder.HasIndex(x => x.WebKeyHash).IsUnique().HasFilter("\"WebKeyHash\" IS NOT NULL");
    }
}

public sealed class QueueSettingsConfiguration : IEntityTypeConfiguration<QueueSettings>
{
    public void Configure(EntityTypeBuilder<QueueSettings> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Settings");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.HasIndex(x => x.TenantId).IsUnique();
    }
}

public sealed class DeviceConfiguration : IEntityTypeConfiguration<Device>
{
    public void Configure(EntityTypeBuilder<Device> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Devices");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.Kind).HasConversion<int>();
        builder.Property(x => x.TokenHash).IsRequired().HasMaxLength(64);
        builder.Property(x => x.PairingCode).HasMaxLength(Device.PairingCodeLength);
        builder.Property(x => x.TenantId).HasMaxLength(64);
        builder.Property(x => x.Name).HasMaxLength(Device.MaxNameLength);
        builder.Property(x => x.VoiceLanguage).IsRequired().HasMaxLength(16);
        builder.HasIndex(x => x.TokenHash).IsUnique();
        builder.HasIndex(x => x.PairingCode).IsUnique().HasFilter("\"PairingCode\" IS NOT NULL");
        builder.HasIndex(x => x.TenantId);
    }
}

public sealed class CounterButtonConfiguration : IEntityTypeConfiguration<CounterButton>
{
    public void Configure(EntityTypeBuilder<CounterButton> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("CounterButtons");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(CounterButton.MaxNameLength);
        builder.Property(x => x.TokenHash).IsRequired().HasMaxLength(64);
        builder.HasIndex(x => x.TokenHash).IsUnique();
        builder.HasIndex(x => x.TenantId);
        builder.HasOne<Counter>().WithMany().HasForeignKey(x => x.CounterId).OnDelete(DeleteBehavior.Cascade);
    }
}
