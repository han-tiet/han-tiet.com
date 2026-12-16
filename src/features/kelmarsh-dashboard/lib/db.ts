import "dotenv/config";
import { PrismaClient } from "@/generated/prisma/kelmarsh-dashboard/client";
import { PrismaPg } from "@prisma/adapter-pg";

// key of type of global differs from auth to avoid clashing if
// both clients are imported in one file
const globalForKelmarsh = global as unknown as {
  kelmarshPrisma?: PrismaClient;
};

// new PrismaPg call only runs when no cached client exists
const prisma =
  globalForKelmarsh.kelmarshPrisma ??
  new PrismaClient({
    adapter: new PrismaPg({
      connectionString: process.env.KELMARSH_DATABASE_URL_POOLED!,
    }),
  });

if (process.env.NODE_ENV !== "production")
  globalForKelmarsh.kelmarshPrisma = prisma;

export default prisma;
