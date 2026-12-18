// 仅保留每个平台与 Git ref 最近创建的一份 ImageBuilder 缓存。
// 由 .github/workflows/Clean-Cache.yml 调用。
module.exports = async ({ github, context, core }) => {
  const repository = { owner: context.repo.owner, repo: context.repo.repo };
  const caches = await github.paginate(github.rest.actions.getActionsCacheList, {
    ...repository,
    per_page: 100,
    sort: "created_at",
    direction: "desc",
  });

  const groups = new Map();
  for (const cache of caches) {
    // 本项目只构建 rockchip/armv8，缓存键格式为：
    // ib-v1-Linux-X64-rockchip-armv8-<OpenWrt 版本>
    const match = /^(ib-v1-Linux-X64-rockchip-armv8)-/.exec(cache.key);
    if (!match) continue;

    const group = JSON.stringify([cache.ref, match[1]]);
    if (!groups.has(group)) groups.set(group, []);
    groups.get(group).push(cache);
  }

  for (const entries of groups.values()) {
    entries.sort((a, b) => b.created_at.localeCompare(a.created_at) || b.id - a.id);
    core.info(`保留 ${entries[0].key}（${entries[0].ref}，id=${entries[0].id}）`);
    for (const cache of entries.slice(1)) {
      core.info(`删除 ${cache.key}（${cache.ref}，id=${cache.id}）`);
      try {
        await github.rest.actions.deleteActionsCacheById({
          ...repository,
          cache_id: cache.id,
        });
      } catch (error) {
        // 其他工作流或 GitHub 自动清理可能已经删除该缓存。
        if (error.status !== 404) throw error;
      }
    }
  }
};
