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
