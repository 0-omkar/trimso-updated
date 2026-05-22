-- ====================================================================
-- REVIEW MODERATION & FLAGGING SYSTEM MIGRATION SCRIPT
-- Run this in your Supabase SQL Editor (https://supabase.com/dashboard)
-- ====================================================================

-- 1. Add moderation columns to reviews table
ALTER TABLE reviews 
ADD COLUMN IF NOT EXISTS moderation_status TEXT DEFAULT 'approved', -- 'pending', 'approved', 'flagged'
ADD COLUMN IF NOT EXISTS is_hidden BOOLEAN DEFAULT FALSE;

-- 2. Create the flagged_content table (if it doesn't exist)
CREATE TABLE IF NOT EXISTS flagged_content (
  id BIGSERIAL PRIMARY KEY,
  review_id BIGINT REFERENCES reviews(id) ON DELETE CASCADE,
  reporter_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
  reason TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- 3. Enable Row Level Security (RLS) on flagged_content
ALTER TABLE flagged_content ENABLE ROW LEVEL SECURITY;

-- 4. Create RLS Policies for flagged_content
-- Policy: Allow authenticated users to report reviews
DROP POLICY IF EXISTS "Allow authenticated users to insert reports" ON flagged_content;
CREATE POLICY "Allow authenticated users to insert reports" 
ON flagged_content 
FOR INSERT 
TO authenticated 
WITH CHECK (auth.uid() = reporter_id);

-- Policy: Allow select for owners, reporters, and admins
DROP POLICY IF EXISTS "Allow select for owners, reporters, and admins" ON flagged_content;
CREATE POLICY "Allow select for owners, reporters, and admins" 
ON flagged_content 
FOR SELECT 
TO authenticated 
USING (
  -- 1. User is an Admin
  EXISTS (
    SELECT 1 FROM profiles 
    WHERE profiles.id = auth.uid() AND profiles.user_type = 'admin'
  ) OR
  -- 2. User is the reporter who submitted the flag
  auth.uid() = reporter_id OR
  -- 3. User owns the salon matching the flagged review
  EXISTS (
    SELECT 1 FROM reviews
    JOIN barber_shops ON reviews.salon_id = barber_shops.id
    WHERE reviews.id = flagged_content.review_id 
      AND barber_shops.owner_id = auth.uid()
  )
);

DROP POLICY IF EXISTS "Allow admins to delete flagged content" ON flagged_content;
CREATE POLICY "Allow admins to delete flagged content" 
ON flagged_content 
FOR DELETE 
TO authenticated 
USING (
  EXISTS (
    SELECT 1 FROM profiles 
    WHERE profiles.id = auth.uid() AND profiles.user_type = 'admin'
  )
);
