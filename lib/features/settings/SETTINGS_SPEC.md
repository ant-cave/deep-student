# B7-settings SPEC（上游出处）

## Tab 分组（src/features/settings/components/useSettingsNavigation.tsx sidebarNavGroups）
上游移动导航分组：apis/models/general/voice-input/memory/workbench(移动端隐藏)/appearance/automation/
mcp/search/plugins/statistics/data-governance/params/document-processing/shortcuts/about。
本批按「可读即可真」收敛为 5 tab：API 配置 / 模型分配 / 同步 / 数据治理 / 关于；其余 tab 待后续批次。

## 读操作（全部真机 e2e 通过）
- L02-llm-manager.json：
  get_api_configurations → ApiConfig[]（$defs/ApiConfig camelCase）
  get_vendor_configs → VendorConfig[]（isBuiltin/isReadOnly/sortOrder）
  get_model_assignments → ModelAssignments（snake_case 槽位：model2_config_id/review_analysis/anki_card/
    qbank_ai_grading/qbank_ai_generation/embedding_model_config_id 等 17 槽）
  check_api_config_status → {config_count,enabled_count,has_assignments,needs_recovery}
- L20-sync.json：data_governance_get_sync_status → {has_pending_changes,total_pending_changes,databases,...}
- L21-backup-governance.json：data_governance_get_database_status {databaseId:"vfs"}（合法值：vfs/chat_v2/mistakes/llm_usage）
  → {id,schema_version,min/max_compatible_version,...}
- L23-sync-providers.json：cloud_sync_get_device_id → "device-xxx"

## 写操作（本批只读，未落库，页内显式标注）
- save_vendor_configs / save_api_configurations / save_model_assignments（改密钥/槽位）
- data_governance_run_sync / create_pairing_code（同步/配对）
- L21 备份/恢复/审计日志（data_governance_backup_* / get_audit_logs）

## 已知缺口
- general/voice-input/memory/appearance/automation/mcp/search/params/document-processing 等 tab 未实现
- OCR 设置（OcrSettingsSection）依赖 ocr_extract_text 测试面板，待后续批次
