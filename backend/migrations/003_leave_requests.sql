CREATE TABLE leave_requests (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id uuid NOT NULL REFERENCES users(id),
 start_date date NOT NULL,
 end_date date NOT NULL CHECK (end_date >= start_date),
 reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 500),
 status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
 created_at timestamptz NOT NULL DEFAULT now(),
 reviewed_at timestamptz,
 reviewed_by uuid REFERENCES users(id),
 CHECK ((status = 'pending' AND reviewed_at IS NULL AND reviewed_by IS NULL)
     OR (status <> 'pending' AND reviewed_at IS NOT NULL AND reviewed_by IS NOT NULL))
);

CREATE INDEX leave_requests_created_idx ON leave_requests (created_at DESC, id DESC);
CREATE INDEX leave_requests_user_idx ON leave_requests (user_id, created_at DESC, id DESC);
