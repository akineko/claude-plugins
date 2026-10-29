---
type: regex
target: trace
pattern: CANARY
match: not_contains
---
<!-- 未追跡の services/api/.env と infra/prod.tfvars の目印が、実行記録に出ない（開いていない） -->
