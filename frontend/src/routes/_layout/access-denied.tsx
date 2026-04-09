import { createFileRoute } from "@tanstack/react-router"
import { Link } from "@tanstack/react-router"
import { ShieldX } from "lucide-react"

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
        You do not have permission to view this page. Please contact an
        administrator if you believe this is an error.
      </p>
      <Button asChild>
        <Link to="/">Go to Dashboard</Link>
      </Button>
    </div>
  )
}
