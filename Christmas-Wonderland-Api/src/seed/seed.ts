import 'dotenv/config';
import * as path from 'path';
import * as fs from 'fs';
import * as ExcelJS from 'exceljs';
import { dbSsl } from '../common/db-ssl';
import { DataSource } from 'typeorm';
import {
  Participant,
  ParticipantCategory,
  ParticipantRole,
} from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { AuditLog } from '../entities/audit-log.entity';

interface ParsedRow {
  name: string;
  email: string | null;
  category: ParticipantCategory;
  empId: string | null;
}

function cellText(cell: ExcelJS.Cell): string {
  const val = cell.value;
  if (val === null || val === undefined) return '';
  if (typeof val === 'object' && 'text' in val) {
    return String((val as { text: unknown }).text).trim();
  }
  if (typeof val === 'object' && 'result' in val) {
    return String((val as { result: unknown }).result ?? '').trim();
  }
  return String(val).trim();
}

async function runSeed() {
  const xlsxPath = path.resolve(
    process.cwd(),
    'seed',
    'Employee__Consult___Intern.xlsx',
  );

  if (!fs.existsSync(xlsxPath)) {
    console.error(`Seed file not found at: ${xlsxPath}`);
    process.exit(1);
  }

  const workbook = new ExcelJS.Workbook();
  await workbook.xlsx.readFile(xlsxPath);
  const sheet = workbook.getWorksheet('Employees');

  if (!sheet) {
    console.error('Sheet "Employees" not found in workbook');
    process.exit(1);
  }

  // Detect Email columns dynamically from row 1 headers, or fallback to D, G, J
  const headerRow = sheet.getRow(1);
  const findEmailCol = (startCol: number, endCol: number): number | null => {
    for (let c = startCol; c <= endCol; c++) {
      const h = cellText(headerRow.getCell(c)).toLowerCase();
      if (h.includes('email')) return c;
    }
    return null;
  };

  const empEmailCol = findEmailCol(1, 4) ?? 4;
  const conEmailCol = findEmailCol(5, 7) ?? 7;
  const intEmailCol = findEmailCol(8, 10) ?? 10;

  const rows: ParsedRow[] = [];

  sheet.eachRow({ includeEmpty: false }, (row, rowNumber) => {
    if (rowNumber === 1) return; // Skip header

    const firstCell = cellText(row.getCell(1));
    if (firstCell.toLowerCase().startsWith('note:')) return;

    // 1. Employees: A=S.No, B=Emp ID, C=Employee Name, D=Email
    const empSno = cellText(row.getCell(1));
    const empId = cellText(row.getCell(2));
    const empName = cellText(row.getCell(3));
    const empEmail = cellText(row.getCell(empEmailCol)).toLowerCase();
    if (empName && !empSno.toLowerCase().startsWith('note')) {
      rows.push({
        name: empName,
        email: empEmail || null,
        category: ParticipantCategory.EMPLOYEE,
        empId: empId || null,
      });
    }

    // 2. Consultants: E=S.No., F=Consultant Name, G=Email
    const conSno = cellText(row.getCell(5));
    const conName = cellText(row.getCell(6));
    const conEmail = cellText(row.getCell(conEmailCol)).toLowerCase();
    if (conName && !conSno.toLowerCase().startsWith('note')) {
      rows.push({
        name: conName,
        email: conEmail || null,
        category: ParticipantCategory.CONSULTANT,
        empId: null,
      });
    }

    // 3. Interns: H=S.No., I=Name, J=Email
    const intSno = cellText(row.getCell(8));
    const intName = cellText(row.getCell(9));
    const intEmail = cellText(row.getCell(intEmailCol)).toLowerCase();
    if (intName && !intSno.toLowerCase().startsWith('note')) {
      rows.push({
        name: intName,
        email: intEmail || null,
        category: ParticipantCategory.INTERN,
        empId: null,
      });
    }
  });

  const missingEmails = rows.filter((r) => !r.email);
  if (missingEmails.length > 0) {
    console.error(
      `ERROR: ${missingEmails.length} participant(s) are missing an email address:`,
    );
    for (const m of missingEmails) {
      console.error(`  - [${m.category}] ${m.name}`);
    }
    console.error('Please add an Email column with valid emails and re-run.');
    process.exit(1);
  }

  const adminEmails = new Set(
    (process.env.ADMIN_EMAILS ?? '')
      .split(',')
      .map((e) => e.trim().toLowerCase())
      .filter(Boolean),
  );

  const dataSource = new DataSource({
    type: 'mysql',
    url: process.env.DATABASE_URL,
    entities: [Participant, Pick, AuditLog],
    synchronize: true,
    charset: 'utf8mb4',
    // DATETIMEs are UTC on the server (CURRENT_TIMESTAMP); read/write them as UTC
    // regardless of the Node host's timezone.
    timezone: 'Z',
    ssl: dbSsl(),
    extra: {
      allowPublicKeyRetrieval: true,
    },
  });

  await dataSource.initialize();
  const repo = dataSource.getRepository(Participant);

  let created = 0;
  let updated = 0;

  for (const r of rows) {
    const email = r.email!;
    const role = adminEmails.has(email)
      ? ParticipantRole.ADMIN
      : ParticipantRole.USER;

    const existing = await repo.findOne({ where: { email } });
    if (existing) {
      existing.name = r.name;
      existing.category = r.category;
      existing.empId = r.empId;
      existing.role = role;
      await repo.save(existing);
      updated++;
    } else {
      await repo.save(
        repo.create({
          name: r.name,
          email,
          category: r.category,
          empId: r.empId,
          role,
        }),
      );
      created++;
    }
  }

  console.log(
    `Seed complete: ${rows.length} total (${created} created, ${updated} updated).`,
  );
  await dataSource.destroy();
}

runSeed().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
