import "server-only";
import { PrismaClient } from "@/generated/prisma/kelmarsh-dashboard/client";
import { PrismaPg } from "@prisma/adapter-pg";

const connectionString = process.env.KELMARSH_DATABASE_URL_POOLED;
if (!connectionString)
  throw new Error("KELMARSH_DATABASE_URL_POOLED is not set");

// One client per server process. In dev, hot reloads re-run this module, so
// the client is kept on global. This to avoid opening a new pool each time.
const globalForKelmarsh = globalThis as unknown as {
  kelmarshPrisma?: PrismaClient;
};

// new PrismaPg call only runs when no cached client exists
const prisma =
  globalForKelmarsh.kelmarshPrisma ??
  new PrismaClient({ adapter: new PrismaPg({ connectionString }) });

if (process.env.NODE_ENV !== "production")
  globalForKelmarsh.kelmarshPrisma = prisma;

export default prisma;
