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

-- ====================================================================
-- MOBILE SUBSCRIPTION (IAP) PROMOTION SYSTEM SCHEMA
-- ====================================================================

-- 1. Create custom enum type for promotion tiers (safely check first)
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'promotion_tier_type') THEN
    CREATE TYPE promotion_tier_type AS ENUM ('none', 'basic', 'premium', 'elite');
  END IF;
END $$;

-- 2. Add promotion status columns to barber_shops table
ALTER TABLE barber_shops 
ADD COLUMN IF NOT EXISTS promotion_tier promotion_tier_type DEFAULT 'none',
ADD COLUMN IF NOT EXISTS promotion_expires_at TIMESTAMP WITH TIME ZONE DEFAULT NULL;

-- 3. Create the owner_subscriptions table for audit logging
CREATE TABLE IF NOT EXISTS owner_subscriptions (
  id BIGSERIAL PRIMARY KEY,
  owner_id UUID REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  salon_id BIGINT REFERENCES barber_shops(id) ON DELETE CASCADE NOT NULL,
  tier promotion_tier_type NOT NULL,
  status TEXT NOT NULL, -- 'active', 'expired', 'past_due', 'cancelled'
  purchase_source TEXT NOT NULL, -- 'apple', 'google', or 'mock'
  purchase_token TEXT NOT NULL UNIQUE, -- Transaction ID (Apple/Google) or Unique Mock Token
  expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- 4. Enable Row Level Security (RLS) on owner_subscriptions
ALTER TABLE owner_subscriptions ENABLE ROW LEVEL SECURITY;

-- 5. RLS Policies
-- Owners can read their own subscriptions
DROP POLICY IF EXISTS "Allow owners to view own subscriptions" ON owner_subscriptions;
CREATE POLICY "Allow owners to view own subscriptions" 
ON owner_subscriptions FOR SELECT TO authenticated
USING (auth.uid() = owner_id);

-- Only backend (service_role) can insert/update subscription logs
DROP POLICY IF EXISTS "Service role absolute write access" ON owner_subscriptions;
CREATE POLICY "Service role absolute write access" 
ON owner_subscriptions FOR ALL TO service_role
USING (true) WITH CHECK (true);

