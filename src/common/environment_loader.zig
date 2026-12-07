const std = @import("std");

pub const EnvironmentVariableResult = struct {
    actor_directory: []const u8,
    catalogue_directory: []const u8,
    universal_scrypt_install_directory: []const u8,
    universal_scrypt_symlink_directory: []const u8,

    alloc: ?std.mem.Allocator = null,

    /// simply returns false if any of the variables are empty
    // (const because can be left as const, no need for var at all since no other methods on the struct)
    pub fn isComplete(self: *const EnvironmentVariableResult) bool {
        return self.actor_directory.len > 0 and
            self.catalogue_directory.len > 0 and
            self.universal_scrypt_install_directory.len > 0 and
            self.universal_scrypt_symlink_directory.len > 0;
    }

    // to be used in cases where the .skenv is used and read with an alloc
    pub fn freeSelf(self: *const EnvironmentVariableResult) void {
        if (self.alloc) |alloc| {
            alloc.free(self.actor_directory);
            alloc.free(self.catalogue_directory);
            alloc.free(self.universal_scrypt_install_directory);
            alloc.free(self.universal_scrypt_symlink_directory);
        }
    }
};

pub fn loadEnvironmentVariables(env: *std.process.Environ.Map, io: std.Io, alloc: std.mem.Allocator) EnvironmentVariableResult {
    const skenv = std.Io.Dir.cwd().openFile(io, ".skenv", .{}) catch null;
    if (skenv) |f| {
        return loadEnvironmentVariablesFromSkenvFile(f, io, alloc) catch {
            return loadEnvironmentVariablesFromEnv(env);
        };
    } else {
        return loadEnvironmentVariablesFromEnv(env);
    }
}

pub fn loadEnvironmentVariablesFromEnv(env: *std.process.Environ.Map) EnvironmentVariableResult {
    return .{
        .actor_directory = env.get("SCRYPTKYDDY_ACTORS") orelse "",
        .catalogue_directory = env.get("SCRYPTKYDDY_LOCALCATALOGUES") orelse "",
        .universal_scrypt_install_directory = env.get("SCRYPTKYDDY_SCRYPTS") orelse "",
        .universal_scrypt_symlink_directory = env.get("SCRYPTKYDDY_BIN") orelse "",
    };
}

// offer a more robust alternative to environment variables; but keep interchangeable with the other function so the
// usages do not need to differ too much. pretend to fetch the environment variables but actually fetch them from a
// secret file called .skenv
pub fn loadEnvironmentVariablesFromSkenvFile(file: std.Io.File, io: std.Io, alloc: std.mem.Allocator) !EnvironmentVariableResult {
    var reader = file.reader(io, &.{});
    const contents = try reader.interface.allocRemaining(alloc, .unlimited);
    defer alloc.free(contents);

    var evr: EnvironmentVariableResult = .{
        .actor_directory = "",
        .catalogue_directory = "",
        .universal_scrypt_install_directory = "",
        .universal_scrypt_symlink_directory = "",
        .alloc = alloc,
    };

    var lines = std.mem.splitScalar(u8, contents, '\n');
    while (lines.next()) |line| {
        const k, const v = std.mem.cutScalar(u8, line, '=') orelse continue;
        const trim_v = std.mem.trim(u8, v, " \t\r");
        if (std.mem.eql(u8, k, "SCRYPTKYDDY_ACTORS")) {
            evr.actor_directory = try evr.alloc.?.dupe(u8, trim_v);
        } else if (std.mem.eql(u8, k, "SCRYPTKYDDY_LOCALCATALOGUES")) {
            evr.catalogue_directory = try evr.alloc.?.dupe(u8, trim_v);
        } else if (std.mem.eql(u8, k, "SCRYPTKYDDY_SCRYPTS")) {
            evr.universal_scrypt_install_directory = try evr.alloc.?.dupe(u8, trim_v);
        } else if (std.mem.eql(u8, k, "SCRYPTKYDDY_BIN")) {
            evr.universal_scrypt_symlink_directory = try evr.alloc.?.dupe(u8, trim_v);
        }
    }
        
    return evr;
}