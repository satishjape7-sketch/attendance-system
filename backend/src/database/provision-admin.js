import bcrypt from 'bcryptjs';
import {z} from 'zod';
import {pool} from './pool.js';
import {passwordSchema} from '../lib/validation.js';

// This explicit operator-only override does not alter account creation or password-change policy.
const initialPassword = process.env.ALLOW_SHORT_INITIAL_ADMIN_PASSWORD === 'true'
 ? z.string().min(8).max(72).refine(value => Buffer.byteLength(value, 'utf8') <= 72)
 : passwordSchema;
const input = z.object({
 ADMIN_EMAIL: z.string().trim().email().max(254).transform(value => value.toLowerCase()),
 ADMIN_NAME: z.string().trim().min(1).max(100).default('Administrator'),
 ADMIN_PASSWORD: initialPassword,
}).parse(process.env);
const client = await pool.connect();
try {
 const hash = await bcrypt.hash(input.ADMIN_PASSWORD, 12);
 await client.query('BEGIN');
 const {rows: [user]} = await client.query(`
  INSERT INTO users(name,email,password_hash,role) VALUES($1,$2,$3,'admin')
  ON CONFLICT(email) DO UPDATE SET password_hash=EXCLUDED.password_hash,
   role='admin',active=true,token_version=users.token_version+1
  RETURNING id,email`, [input.ADMIN_NAME,input.ADMIN_EMAIL,hash]);
 await client.query("INSERT INTO audit_events(action,target_id) VALUES('admin.provisioned_by_operator',$1)", [user.id]);
 await client.query('COMMIT');
 console.log('Administrator provisioned:', user.email);
} catch (error) {
 await client.query('ROLLBACK');
 throw error;
} finally { client.release(); await pool.end(); }
