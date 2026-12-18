-- Run this in your Supabase SQL Editor

-- WARNING: This will delete any existing test messages!
drop table if exists messages;
drop table if exists conversations;

-- 1. Create Conversations Table
create table if not exists conversations (
  id uuid default gen_random_uuid() primary key,
  user_id text not null, -- Stores the Clerk user ID
  title text not null default 'New Chat',
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- 2. Create Messages Table
create table if not exists messages (
  id uuid default gen_random_uuid() primary key,
  conversation_id uuid references conversations(id) on delete cascade not null,
  user_id text not null,
  role text not null, -- 'user' or 'ai'
  content text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Add indexes for faster queries
create index if not exists idx_conversations_user_id on conversations(user_id);
create index if not exists idx_messages_conversation_id on messages(conversation_id);

-- Disable RLS for now so the Next.js frontend can insert/select using the anon key.
-- (For production, you should set up Clerk JWT templates and enable RLS)
alter table conversations disable row level security;
alter table messages disable row level security;
