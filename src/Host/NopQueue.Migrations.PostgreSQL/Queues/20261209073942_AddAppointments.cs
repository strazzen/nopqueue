using System;
using System.Collections.Generic;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace NopQueue.Migrations.PostgreSQL.Queues
{
    /// <inheritdoc />
    public partial class AddAppointments : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "AppointmentId",
                schema: "queues",
                table: "Tickets",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "AssignedCounterId",
                schema: "queues",
                table: "Tickets",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "CancelHoursBefore",
                schema: "queues",
                table: "Settings",
                type: "integer",
                nullable: false,
                defaultValue: 2); // existing companies get the defaults

            migrationBuilder.AddColumn<int>(
                name: "CheckInEarlyMinutes",
                schema: "queues",
                table: "Settings",
                type: "integer",
                nullable: false,
                defaultValue: 60); // existing companies get the defaults

            migrationBuilder.AddColumn<int>(
                name: "CheckInRadiusMeters",
                schema: "queues",
                table: "Settings",
                type: "integer",
                nullable: false,
                defaultValue: 300); // existing companies get the defaults

            migrationBuilder.AddColumn<int>(
                name: "MaxBookingDaysAhead",
                schema: "queues",
                table: "Settings",
                type: "integer",
                nullable: false,
                defaultValue: 60); // existing companies get the defaults

            migrationBuilder.CreateTable(
                name: "AgendaBlocks",
                schema: "queues",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    TenantId = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    CounterId = table.Column<Guid>(type: "uuid", nullable: false),
                    StartUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    EndUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    Reason = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AgendaBlocks", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "AgendaWindows",
                schema: "queues",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    TenantId = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    CounterId = table.Column<Guid>(type: "uuid", nullable: false),
                    Day = table.Column<int>(type: "integer", nullable: false),
                    Start = table.Column<TimeOnly>(type: "time without time zone", nullable: false),
                    End = table.Column<TimeOnly>(type: "time without time zone", nullable: false),
                    TypeIds = table.Column<List<Guid>>(type: "uuid[]", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AgendaWindows", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "Appointments",
                schema: "queues",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    TenantId = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    SiteId = table.Column<Guid>(type: "uuid", nullable: false),
                    ServiceId = table.Column<Guid>(type: "uuid", nullable: false),
                    TypeId = table.Column<Guid>(type: "uuid", nullable: false),
                    CounterId = table.Column<Guid>(type: "uuid", nullable: false),
                    StartUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    EndUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    Status = table.Column<int>(type: "integer", nullable: false),
                    Code = table.Column<string>(type: "character varying(6)", maxLength: 6, nullable: false),
                    VisitorUserId = table.Column<Guid>(type: "uuid", nullable: true),
                    GuestName = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    GuestPhone = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: true),
                    Notes = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: true),
                    BookedByStaff = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    CheckedInAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    CancelledAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                    TicketId = table.Column<Guid>(type: "uuid", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_Appointments", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "AppointmentTypes",
                schema: "queues",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    TenantId = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    SiteId = table.Column<Guid>(type: "uuid", nullable: false),
                    ServiceId = table.Column<Guid>(type: "uuid", nullable: false),
                    Name = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                    Description = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: true),
                    DurationMinutes = table.Column<int>(type: "integer", nullable: false),
                    BookableByVisitors = table.Column<bool>(type: "boolean", nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    SortOrder = table.Column<int>(type: "integer", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AppointmentTypes", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_Tickets_AppointmentId",
                schema: "queues",
                table: "Tickets",
                column: "AppointmentId",
                unique: true,
                filter: "\"AppointmentId\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_AgendaBlocks_CounterId_StartUtc",
                schema: "queues",
                table: "AgendaBlocks",
                columns: new[] { "CounterId", "StartUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_AgendaWindows_CounterId",
                schema: "queues",
                table: "AgendaWindows",
                column: "CounterId");

            migrationBuilder.CreateIndex(
                name: "IX_Appointments_CounterId_StartUtc",
                schema: "queues",
                table: "Appointments",
                columns: new[] { "CounterId", "StartUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_Appointments_SiteId_StartUtc",
                schema: "queues",
                table: "Appointments",
                columns: new[] { "SiteId", "StartUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_Appointments_Status_EndUtc",
                schema: "queues",
                table: "Appointments",
                columns: new[] { "Status", "EndUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_Appointments_VisitorUserId_StartUtc",
                schema: "queues",
                table: "Appointments",
                columns: new[] { "VisitorUserId", "StartUtc" });

            migrationBuilder.CreateIndex(
                name: "UX_Appointments_BookedCode",
                schema: "queues",
                table: "Appointments",
                columns: new[] { "TenantId", "Code" },
                unique: true,
                filter: "\"Status\" = 0");

            migrationBuilder.CreateIndex(
                name: "IX_AppointmentTypes_ServiceId_Name",
                schema: "queues",
                table: "AppointmentTypes",
                columns: new[] { "ServiceId", "Name" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_AppointmentTypes_SiteId",
                schema: "queues",
                table: "AppointmentTypes",
                column: "SiteId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "AgendaBlocks",
                schema: "queues");

            migrationBuilder.DropTable(
                name: "AgendaWindows",
                schema: "queues");

            migrationBuilder.DropTable(
                name: "Appointments",
                schema: "queues");

            migrationBuilder.DropTable(
                name: "AppointmentTypes",
                schema: "queues");

            migrationBuilder.DropIndex(
                name: "IX_Tickets_AppointmentId",
                schema: "queues",
                table: "Tickets");

            migrationBuilder.DropColumn(
                name: "AppointmentId",
                schema: "queues",
                table: "Tickets");

            migrationBuilder.DropColumn(
                name: "AssignedCounterId",
                schema: "queues",
                table: "Tickets");

            migrationBuilder.DropColumn(
                name: "CancelHoursBefore",
                schema: "queues",
                table: "Settings");

            migrationBuilder.DropColumn(
                name: "CheckInEarlyMinutes",
                schema: "queues",
                table: "Settings");

            migrationBuilder.DropColumn(
                name: "CheckInRadiusMeters",
                schema: "queues",
                table: "Settings");

            migrationBuilder.DropColumn(
                name: "MaxBookingDaysAhead",
                schema: "queues",
                table: "Settings");
        }
    }
}
