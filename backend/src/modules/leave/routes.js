import {Router} from 'express';
import {z} from 'zod';
import {pool} from '../../database/pool.js';
import {AppError} from '../../lib/errors.js';
import {dateSchema, historySchema} from '../../lib/validation.js';
import {adminOnly, authenticate} from '../../middleware/auth.js';

const leaveDate = dateSchema.refine(value => !value.startsWith('0000-'));
const submission = z.object({
 startDate: leaveDate,
 endDate: leaveDate,
 reason: z.string().trim().min(1).max(500).refine(value => !value.includes('\0')),
}).strict().refine(value => value.startDate <= value.endDate, 'Invalid date range');
const decision = z.object({status: z.enum(['approved', 'rejected'])}).strict();

export const leaveRoutes = Router();
leaveRoutes.use(authenticate);

leaveRoutes.get('/', async (req, res) => {
 const {page, limit} = historySchema.parse(req.query);
 const {status, search} = z.object({
  status: z.enum(['pending', 'approved', 'rejected']).optional(),
  search: z.string().trim().max(100).default(''),
 }).parse(req.query);
 const selectedUser = req.user.role === 'admin' ? null : req.user.id;
 const [{rows}, {rows: [summary]}] = await Promise.all([pool.query(`
  SELECT l.id, u.name AS employee_name, u.email AS employee_email,
         l.start_date::text, l.end_date::text, (l.end_date - l.start_date + 1) AS days,
         l.reason, l.status, l.created_at, l.reviewed_at, reviewer.name AS reviewed_by_name
  FROM leave_requests l JOIN users u ON u.id = l.user_id
  LEFT JOIN users reviewer ON reviewer.id = l.reviewed_by
  WHERE ($1::uuid IS NULL OR l.user_id = $1)
    AND ($2::text IS NULL OR l.status = $2)
    AND ($3::text = '' OR position(lower($3) in lower(u.name || ' ' || u.email || ' ' || l.reason)) > 0)
  ORDER BY l.created_at DESC, l.id DESC
  LIMIT $4 OFFSET $5`,
  [selectedUser, status ?? null, search, limit + 1, (page - 1) * limit]),
  pool.query(`SELECT count(*)::int AS total,
    count(*) FILTER (WHERE status = 'pending')::int AS pending,
    count(*) FILTER (WHERE status = 'approved')::int AS approved,
    count(*) FILTER (WHERE status = 'rejected')::int AS rejected
    FROM leave_requests WHERE $1::uuid IS NULL OR user_id = $1`, [selectedUser])]);
 res.json({data: rows.slice(0, limit), page, hasMore: rows.length > limit, summary});
});

leaveRoutes.post('/', async (req, res) => {
 if (req.user.role !== 'employee') {
  throw new AppError(403, 'FORBIDDEN', 'Employee access required');
 }
 const {startDate, endDate, reason} = submission.parse(req.body);
 const {rows} = await pool.query(`
  INSERT INTO leave_requests (user_id, start_date, end_date, reason)
  VALUES ($1, $2, $3, $4) RETURNING id, status`,
  [req.user.id, startDate, endDate, reason]);
 res.status(201).json({data: rows[0]});
});

leaveRoutes.patch('/:id', adminOnly, async (req, res) => {
 const id = z.string().uuid().parse(req.params.id);
 const {status} = decision.parse(req.body);
 const {rows} = await pool.query(`
  UPDATE leave_requests SET status = $2, reviewed_by = $3, reviewed_at = now()
  WHERE id = $1 AND status = 'pending' RETURNING id, status`, [id, status, req.user.id]);
 if (!rows.length) {
  const existing = await pool.query('SELECT status FROM leave_requests WHERE id = $1', [id]);
  if (!existing.rowCount) throw new AppError(404, 'NOT_FOUND', 'Leave request not found');
  if (existing.rows[0].status !== status) {
   throw new AppError(409, 'ALREADY_REVIEWED', 'This request has already been reviewed');
  }
 }
 res.json({data: {id, status}});
});
