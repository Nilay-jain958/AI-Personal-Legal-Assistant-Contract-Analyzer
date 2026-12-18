# Law AI - Mobile Integration Documentation

This document provides the mobile application team (React Native/Expo, Flutter, or Native) with the necessary architecture, API specifications, and database schema to build the mobile version of the Law AI application.

> [!NOTE]
> The backend architecture is fully decoupled. The mobile application will interact with the exact same APIs and databases as the current Next.js web application.

---

## 1. System Architecture

The Law AI platform relies on three core services:
1. **Authentication**: [Clerk](https://clerk.dev/)
2. **Database & Chat History**: [Supabase](https://supabase.com/) (PostgreSQL)
3. **AI Inference Server**: Custom Python FastAPI Server

**Data Flow**:
1. Mobile App authenticates the user via Clerk.
2. Mobile App connects directly to Supabase to read/write `conversations` and `messages`.
3. Mobile App calls the FastAPI backend to generate AI responses using Server-Sent Events (SSE) for streaming text.

---

## 2. Authentication (Clerk)

You must use the official Clerk SDK for your framework (e.g., `@clerk/clerk-expo` for React Native).

### Onboarding Requirement
New users must provide their region (State/UT in India) before they can use the AI. 
- **Check**: Verify if `user.unsafeMetadata.onboardingComplete` is `true`.
- **Action**: If `false`, route the user to an Onboarding screen.
- **Update**: Once they select a region, update the user object:
  ```javascript
  await user.update({
    unsafeMetadata: {
      region: "Maharashtra", // Selected state
      onboardingComplete: true
    }
  });
  ```

---

## 3. Database Schema (Supabase)

The mobile app must connect to Supabase using the official Supabase Client SDK.

### Table: `conversations`
Used to group messages into chat sessions.
- `id` (uuid, Primary Key)
- `user_id` (text, matches Clerk User ID)
- `title` (text, default 'New Chat')
- `created_at` (timestampz)
- `updated_at` (timestampz)

### Table: `messages`
Stores the actual chat transcripts.
- `id` (uuid, Primary Key)
- `conversation_id` (uuid, Foreign Key to `conversations.id`)
- `user_id` (text, matches Clerk User ID)
- `role` (text, either `'user'` or `'ai'`)
- `content` (text, the message body)
- `created_at` (timestampz)

> [!CAUTION]
> **Row Level Security (RLS)** is currently disabled for the MVP but **will be enabled** prior to production. The mobile app MUST be configured to request a Supabase JWT from Clerk and attach it to the Supabase client headers.

---

## 4. AI Inference API (FastAPI)

This is the core engine that generates the legal responses. It utilizes LangChain, embeddings, and vector stores to ensure zero-hallucination responses based on Indian Law.

- **Endpoint**: `POST <FASTAPI_URL>/legal-query`
- **Headers**: `Content-Type: application/json`

### Request Payload
```json
{
  "user_id": "user_2aX...",          // The Clerk User ID
  "region": "Maharashtra",            // From user.unsafeMetadata.region
  "question": "What is the punishment for theft?"
}
```

### Response Format (Server-Sent Events)
The endpoint does **not** return a standard JSON response. It streams the response using Server-Sent Events (SSE). 

You must parse the stream chunk-by-chunk to create a "typing" effect in the UI.

**Example Stream Output**:
```text
data: {"text": "Under "}

data: {"text": "Section 378 "}

data: {"text": "of the BNS..."}
```

### React Native Implementation Example (SSE)
To handle SSE in React Native, standard `fetch` does not support streaming bodies out-of-the-box. You must use a polyfill or library like `react-native-sse` or `fetch-polyfill`.

```javascript
const response = await fetch("https://<FASTAPI_URL>/legal-query", {
  method: "POST",
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({
    user_id: user.id,
    region: user.unsafeMetadata.region,
    question: text
  })
});

// Implementation depends on the chosen SSE library
```

---

## 5. Standard Chat Flow

When a user sends a message, execute the following sequence:

1. **Check Conversation**: If `activeConvId` is null, create a new row in `conversations` with a generated title (e.g., first 30 chars of the question).
2. **Save User Message**: Insert the user's message into the `messages` table in Supabase.
3. **Update Timestamp**: Update the `updated_at` field on the active `conversations` row.
4. **Call AI API**: Send the `POST /legal-query` request to the FastAPI server.
5. **Stream UI**: As SSE chunks arrive, append the text to a temporary AI message object in the UI state.
6. **Save AI Message**: Once the stream completes, insert the full concatenated AI response into the `messages` table in Supabase.
