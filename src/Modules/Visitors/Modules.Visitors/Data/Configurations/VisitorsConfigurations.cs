using FSH.Modules.Visitors.Domain;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace FSH.Modules.Visitors.Data.Configurations;

internal sealed class VisitorProfileConfiguration : IEntityTypeConfiguration<VisitorProfile>
{
    public void Configure(EntityTypeBuilder<VisitorProfile> builder)
    {
        builder.ToTable("Profiles");
        builder.HasKey(p => p.Id);
        builder.Property(p => p.Id).ValueGeneratedNever();
        builder.Property(p => p.FirstName).HasMaxLength(VisitorProfile.MaxNameLength).IsRequired();
        builder.Property(p => p.LastName).HasMaxLength(VisitorProfile.MaxNameLength).IsRequired();
        builder.Property(p => p.Phone).HasMaxLength(VisitorProfile.MaxPhoneLength).IsRequired();
        builder.Property(p => p.Email).HasMaxLength(VisitorProfile.MaxEmailLength);
    }
}

internal sealed class CompanyLinkConfiguration : IEntityTypeConfiguration<CompanyLink>
{
    public void Configure(EntityTypeBuilder<CompanyLink> builder)
    {
        builder.ToTable("CompanyLinks");
        builder.HasKey(l => l.Id);
        builder.Property(l => l.Id).ValueGeneratedNever();
        builder.Property(l => l.CompanyId).HasMaxLength(64).IsRequired();
        builder.HasIndex(l => new { l.UserId, l.CompanyId }).IsUnique();
        builder.HasIndex(l => new { l.CompanyId, l.LastSeenUtc });
    }
}
