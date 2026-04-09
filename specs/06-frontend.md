# Spec 06: Frontend — RBAC UI + Metrics Dashboard

## Step 0: Regenerate OpenAPI Client

After backend changes, regenerate types:
```bash
cd frontend && npx @hey-api/openapi-ts
```
This updates `types.gen.ts` (`UserPublic` gets `role` instead of `is_superuser`) and `sdk.gen.ts` (adds metrics endpoint).

If auto-generation isn't available without running backend, manually update `types.gen.ts` — replace `is_superuser?: boolean` with `role?: string` in all User types.

---

## File A: `frontend/src/hooks/usePermissions.ts` (NEW)

Central hook deriving UI capabilities from role:

```typescript
import useAuth from "./useAuth"

type UserRole = "admin" | "manager" | "member"

interface Permissions {
  canListUsers: boolean
  canCreateUser: boolean
  canViewMetrics: boolean
  canUpdateAnyProfile: boolean
  isAdmin: boolean
  isManager: boolean
  role: UserRole | undefined
}

const usePermissions = (): Permissions => {
  const { user } = useAuth()
  const role = user?.role as UserRole | undefined

  return {
    canListUsers: role === "admin" || role === "manager",
    canCreateUser: role === "admin",
    canViewMetrics: role === "admin" || role === "manager",
    canUpdateAnyProfile: role === "admin",
    isAdmin: role === "admin",
    isManager: role === "manager",
    role,
  }
}

export default usePermissions
```

---

## File B: `frontend/src/components/Sidebar/AppSidebar.tsx`

### Import
Add:
```typescript
import { BarChart3 } from "lucide-react"
import usePermissions from "@/hooks/usePermissions"
```

### Logic (line 20-25)

**Before:**
```typescript
const { user: currentUser } = useAuth()

const items = currentUser?.is_superuser
  ? [...baseItems, { icon: Users, title: "Admin", path: "/admin" }]
  : baseItems
```

**After:**
```typescript
const { canListUsers, canViewMetrics } = usePermissions()

const items: Item[] = [...baseItems]
if (canListUsers) {
  items.push({ icon: Users, title: "Admin", path: "/admin" })
}
if (canViewMetrics) {
  items.push({ icon: BarChart3, title: "Metrics", path: "/metrics" })
}
```

Keep `useAuth` import for `<User>` component in footer (line 37 still needs `currentUser`).

---

## File C: `frontend/src/routes/_layout/admin.tsx`

### beforeLoad guard (line 21-27)

**Before:**
```typescript
const user = await UsersService.readUserMe()
if (!user.is_superuser) {
  throw redirect({ to: "/" })
}
```

**After:**
```typescript
const user = await UsersService.readUserMe()
if (user.role !== "admin" && user.role !== "manager") {
  throw redirect({ to: "/" })
}
```

### Admin component (line 58-73) — conditional AddUser

**Before:**
```typescript
function Admin() {
  return (
    <div className="flex flex-col gap-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight">Users</h1>
          <p className="text-muted-foreground">
            Manage user accounts and permissions
          </p>
        </div>
        <AddUser />
      </div>
      <UsersTable />
    </div>
  )
}
```

**After:**
```typescript
function Admin() {
  const { isAdmin } = usePermissions()

  return (
    <div className="flex flex-col gap-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold tracking-tight">Users</h1>
          <p className="text-muted-foreground">
            Manage user accounts and permissions
          </p>
        </div>
        {isAdmin && <AddUser />}
      </div>
      <UsersTable />
    </div>
  )
}
```

Add import: `import usePermissions from "@/hooks/usePermissions"`

---

## File D: `frontend/src/routes/_layout/metrics.tsx` (NEW)

New route file — metrics dashboard. Beautiful with cards + charts.

```typescript
import { useQuery } from "@tanstack/react-query"
import { createFileRoute, redirect } from "@tanstack/react-router"
import { BarChart3, FileText, Users } from "lucide-react"

import { UsersService } from "@/client"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"

export const Route = createFileRoute("/_layout/metrics")({
  component: Metrics,
  beforeLoad: async () => {
    const user = await UsersService.readUserMe()
    if (user.role !== "admin" && user.role !== "manager") {
      throw redirect({ to: "/" })
    }
  },
  head: () => ({
    meta: [{ title: "Metrics - FastAPI Template" }],
  }),
})

function Metrics() {
  const { data, isLoading } = useQuery({
    queryKey: ["metrics"],
    queryFn: async () => {
      const response = await fetch("/api/v1/metrics/", {
        headers: {
          Authorization: `Bearer ${localStorage.getItem("access_token")}`,
        },
      })
      return response.json()
    },
  })

  if (isLoading) {
    return <div className="text-muted-foreground">Loading metrics...</div>
  }

  const usersByRole = data?.users_by_role ?? {}

  return (
    <div className="flex flex-col gap-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Metrics</h1>
        <p className="text-muted-foreground">Platform overview and insights</p>
      </div>

      {/* Stat Cards */}
      <div className="grid gap-4 md:grid-cols-3">
        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium">Total Users</CardTitle>
            <Users className="size-4 text-muted-foreground" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{data?.total_users ?? 0}</div>
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium">Total Items</CardTitle>
            <FileText className="size-4 text-muted-foreground" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{data?.total_items ?? 0}</div>
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium">Active Roles</CardTitle>
            <BarChart3 className="size-4 text-muted-foreground" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">
              {Object.keys(usersByRole).length}
            </div>
          </CardContent>
        </Card>
      </div>

      {/* Users by Role Breakdown */}
      <Card>
        <CardHeader>
          <CardTitle>Users by Role</CardTitle>
        </CardHeader>
        <CardContent>
          <div className="space-y-4">
            {Object.entries(usersByRole).map(([role, count]) => {
              const total = data?.total_users || 1
              const percentage = Math.round(((count as number) / total) * 100)
              return (
                <div key={role} className="flex items-center gap-4">
                  <div className="w-20 text-sm font-medium capitalize">
                    {role}
                  </div>
                  <div className="flex-1">
                    <div className="h-2 rounded-full bg-muted">
                      <div
                        className="h-2 rounded-full bg-primary"
                        style={{ width: `${percentage}%` }}
                      />
                    </div>
                  </div>
                  <div className="w-16 text-right text-sm text-muted-foreground">
                    {count as number} ({percentage}%)
                  </div>
                </div>
              )
            })}
          </div>
        </CardContent>
      </Card>
    </div>
  )
}
```

Note: Using `fetch` directly for metrics since the auto-generated client may not have the metrics endpoint yet. Once client is regenerated, replace with service call.

---

## File E: `frontend/src/components/Admin/AddUser.tsx`

### Form schema (line 34-51)

Replace `is_superuser` with `role`:

**Before:**
```typescript
is_superuser: z.boolean(),
is_active: z.boolean(),
```

**After:**
```typescript
role: z.enum(["admin", "manager", "member"]),
is_active: z.boolean(),
```

### Default values (line 64-71)

**Before:**
```typescript
is_superuser: false,
is_active: false,
```

**After:**
```typescript
role: "member",
is_active: false,
```

### Form field (line 188-202) — replace Checkbox with Select

**Before:**
```tsx
<FormField
  control={form.control}
  name="is_superuser"
  render={({ field }) => (
    <FormItem className="flex items-center gap-3 space-y-0">
      <FormControl>
        <Checkbox checked={field.value} onCheckedChange={field.onChange} />
      </FormControl>
      <FormLabel className="font-normal">Is superuser?</FormLabel>
    </FormItem>
  )}
/>
```

**After:**
```tsx
<FormField
  control={form.control}
  name="role"
  render={({ field }) => (
    <FormItem>
      <FormLabel>Role</FormLabel>
      <Select onValueChange={field.onChange} defaultValue={field.value}>
        <FormControl>
          <SelectTrigger>
            <SelectValue placeholder="Select role" />
          </SelectTrigger>
        </FormControl>
        <SelectContent>
          <SelectItem value="admin">Admin</SelectItem>
          <SelectItem value="manager">Manager</SelectItem>
          <SelectItem value="member">Member</SelectItem>
        </SelectContent>
      </Select>
      <FormMessage />
    </FormItem>
  )}
/>
```

Add imports:
```typescript
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from "@/components/ui/select"
```

Remove `Checkbox` import if no longer used.

---

## File F: `frontend/src/components/Admin/EditUser.tsx`

Same changes as AddUser:

### Form schema (line 44-45)
`is_superuser: z.boolean().optional()` → `role: z.enum(["admin", "manager", "member"]).optional()`

### Default values (line 71)
`is_superuser: user.is_superuser` → `role: user.role ?? "member"`

### Form field (line 189-202) — Checkbox → Select (same pattern as AddUser)

Add Select imports, remove Checkbox import.

---

## File G: `frontend/src/components/Admin/columns.tsx`

### Role column (line 42-49)

**Before:**
```typescript
{
  accessorKey: "is_superuser",
  header: "Role",
  cell: ({ row }) => (
    <Badge variant={row.original.is_superuser ? "default" : "secondary"}>
      {row.original.is_superuser ? "Superuser" : "User"}
    </Badge>
  ),
},
```

**After:**
```typescript
{
  accessorKey: "role",
  header: "Role",
  cell: ({ row }) => {
    const role = row.original.role
    const variant =
      role === "admin" ? "default" : role === "manager" ? "outline" : "secondary"
    return (
      <Badge variant={variant} className="capitalize">
        {role}
      </Badge>
    )
  },
},
```

---

## File H: `frontend/src/components/Admin/UserActionsMenu.tsx`

### Conditional edit/delete (line 19-25)

Add permission check — only admins see edit/delete:

**Before:**
```typescript
export const UserActionsMenu = ({ user }: UserActionsMenuProps) => {
  const [open, setOpen] = useState(false)
  const { user: currentUser } = useAuth()

  if (user.id === currentUser?.id) {
    return null
  }
```

**After:**
```typescript
import usePermissions from "@/hooks/usePermissions"

export const UserActionsMenu = ({ user }: UserActionsMenuProps) => {
  const [open, setOpen] = useState(false)
  const { user: currentUser } = useAuth()
  const { isAdmin } = usePermissions()

  if (user.id === currentUser?.id || !isAdmin) {
    return null
  }
```

---

## File I: `frontend/src/routes/_layout/settings.tsx`

### Fix superuser tab logic (line 28-29)

**Before:**
```typescript
const finalTabs = currentUser?.is_superuser
  ? tabsConfig.slice(0, 3)
  : tabsConfig
```

**After:**
```typescript
const finalTabs = currentUser?.role === "admin"
  ? tabsConfig.slice(0, 3)
  : tabsConfig
```

---

---

## File J: `frontend/src/routes/_layout/access-denied.tsx` (NEW)

Dedicated "Access Denied" page. Task requires:
> *Show a friendly "Forbidden" or "Access Denied" message if navigating directly to unauthorized routes*

```typescript
import { createFileRoute } from "@tanstack/react-router"
import { ShieldX } from "lucide-react"
import { Link } from "@tanstack/react-router"

import { Button } from "@/components/ui/button"

export const Route = createFileRoute("/_layout/access-denied")({
  component: AccessDenied,
  head: () => ({
    meta: [{ title: "Access Denied - FastAPI Template" }],
  }),
})

function AccessDenied() {
  return (
    <div className="flex flex-col items-center justify-center gap-4 py-16">
      <ShieldX className="size-16 text-destructive" />
      <h1 className="text-2xl font-bold">Access Denied</h1>
      <p className="text-muted-foreground text-center max-w-md">
        You do not have permission to view this page.
        Please contact an administrator if you believe this is an error.
      </p>
      <Button asChild>
        <Link to="/">Go to Dashboard</Link>
      </Button>
    </div>
  )
}
```

### Update route guards to redirect to `/access-denied` instead of `/`

**File C: `admin.tsx` beforeLoad** — change redirect:
```typescript
throw redirect({ to: "/access-denied" })
```

**File D: `metrics.tsx` beforeLoad** — same:
```typescript
throw redirect({ to: "/access-denied" })
```

---

## File K: `frontend/tests/admin.spec.ts` — Update Playwright e2e tests

### `test("Create a superuser", ...)` (line 45-67)
Rename to `test("Create an admin user", ...)`. Update:

**Line 56:** `await page.getByLabel("Is superuser?").check()` →
```typescript
await page.getByLabel("Role").click()
await page.getByRole("option", { name: "Admin" }).click()
```

**Line 66:** `await expect(userRow.getByText("Superuser")).toBeVisible()` →
```typescript
await expect(userRow.getByText("admin")).toBeVisible()
```

### `test("Non-superuser cannot access admin page", ...)` (line 185)
Rename to `test("Member cannot access admin page", ...)`

### `test("Superuser can access admin page", ...)` (line 198)
Rename to `test("Admin can access admin page", ...)`

### `test("Non-superuser cannot access admin page", ...)` (line 185-196)
Update assertion — now redirects to `/access-denied` instead of `/`:
**Before:** `await expect(page).not.toHaveURL(/\/admin/)`
**After:** `await expect(page).toHaveURL(/\/access-denied/)`

---

## Summary

| File | Action | What Changes |
|------|--------|-------------|
| `hooks/usePermissions.ts` | New | Central permissions hook |
| `components/Sidebar/AppSidebar.tsx` | Modify | Role-based nav items + Metrics link |
| `routes/_layout/admin.tsx` | Modify | Role guard + conditional AddUser |
| `routes/_layout/metrics.tsx` | New | Metrics dashboard with cards + bar chart |
| `components/Admin/AddUser.tsx` | Modify | Checkbox → Select for role |
| `components/Admin/EditUser.tsx` | Modify | Checkbox → Select for role |
| `components/Admin/columns.tsx` | Modify | Role badge with variants |
| `components/Admin/UserActionsMenu.tsx` | Modify | Admin-only edit/delete |
| `routes/_layout/settings.tsx` | Modify | `is_superuser` → `role === "admin"` |
| `routes/_layout/access-denied.tsx` | New | "Access Denied" page with friendly message |
| `tests/admin.spec.ts` | Modify | Update e2e tests: superuser→admin, checkbox→select, access-denied redirect |

## Dependencies
- Backend specs 01-04 must be done (API returns `role` field)
- OpenAPI client regeneration or manual type update
- shadcn `Select` component — **verified installed** (`select.tsx` exists)

## Risks
- TanStack Router auto-generates `routeTree.gen.ts` — adding `metrics.tsx` requires running the dev server or route generation command
- Metrics page uses direct `fetch` — should migrate to generated client after regen
- Playwright e2e test for role Select may need `getByRole("combobox")` instead of `getByLabel("Role")` depending on shadcn Select rendering
