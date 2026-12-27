/*
# Receipt storage bucket

1. Storage
- Creates a private `receipts` bucket for payment receipt files.
- Members (authenticated, active) may upload files only into their own folder
  named with their user id (`<uid>/filename`).
- Members may read only their own receipts; admins can read all receipts.
- No deletes: submitted receipts are kept as part of the payment record.

2. Security
- All policies scoped to the receipts bucket only.
- Upload limited to image and pdf types enforced in the app, and path
  ownership enforced here.
*/

INSERT INTO storage.buckets (id, name, public)
VALUES ('receipts', 'receipts', false)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "receipts_insert_own" ON storage.objects;
CREATE POLICY "receipts_insert_own"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'receipts'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS "receipts_select_own" ON storage.objects;
CREATE POLICY "receipts_select_own"
ON storage.objects FOR SELECT
TO authenticated
USING (
  bucket_id = 'receipts'
  AND (
    (storage.foldername(name))[1] = auth.uid()::text
    OR EXISTS (
      SELECT 1 FROM profiles p
      WHERE p.id = auth.uid() AND p.role = 'admin' AND p.status = 'active'
    )
  )
);