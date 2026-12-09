using FSH.Modules.Queues.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace FSH.Modules.Queues.Data.Configurations;

public sealed class AppointmentTypeConfiguration : IEntityTypeConfiguration<AppointmentType>
{
    public void Configure(EntityTypeBuilder<AppointmentType> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("AppointmentTypes");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Name).IsRequired().HasMaxLength(AppointmentType.MaxNameLength);
        builder.Property(x => x.Description).HasMaxLength(AppointmentType.MaxDescriptionLength);
        builder.HasIndex(x => new { x.ServiceId, x.Name }).IsUnique();
        builder.HasIndex(x => x.SiteId);
    }
}

public sealed class AgendaWindowConfiguration : IEntityTypeConfiguration<AgendaWindow>
{
    public void Configure(EntityTypeBuilder<AgendaWindow> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("AgendaWindows");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Day).HasConversion<int>();
        builder.HasIndex(x => x.CounterId);
    }
}

public sealed class AgendaBlockConfiguration : IEntityTypeConfiguration<AgendaBlock>
{
    public void Configure(EntityTypeBuilder<AgendaBlock> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("AgendaBlocks");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Reason).HasMaxLength(AgendaBlock.MaxReasonLength);
        builder.HasIndex(x => new { x.CounterId, x.StartUtc });
    }
}

public sealed class AppointmentConfiguration : IEntityTypeConfiguration<Appointment>
{
    public void Configure(EntityTypeBuilder<Appointment> builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.ToTable("Appointments");
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Id).ValueGeneratedNever();
        builder.Property(x => x.TenantId).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Status).HasConversion<int>();
        builder.Property(x => x.Code).IsRequired().HasMaxLength(Appointment.CodeLength);
        builder.Property(x => x.GuestName).HasMaxLength(Appointment.MaxNameLength);
        builder.Property(x => x.GuestPhone).HasMaxLength(Appointment.MaxPhoneLength);
        builder.Property(x => x.Notes).HasMaxLength(Appointment.MaxNotesLength);
        // The kiosk finds a booked appointment by its code within the company.
        builder.HasIndex(x => new { x.TenantId, x.Code }).IsUnique().HasFilter("\"Status\" = 0").HasDatabaseName("UX_Appointments_BookedCode");
        builder.HasIndex(x => new { x.CounterId, x.StartUtc });
        builder.HasIndex(x => new { x.SiteId, x.StartUtc });
        builder.HasIndex(x => new { x.VisitorUserId, x.StartUtc });
        builder.HasIndex(x => new { x.Status, x.EndUtc });
    }
}
