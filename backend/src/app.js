const path = require("path");
const express = require("express");
const cors = require("cors");
const config = require("./config");

const authRoutes = require("./routes/auth");
const userRoutes = require("./routes/user");
const trainingSessionRoutes = require("./routes/trainingSession");
const angleTestRoutes = require("./routes/angleTest");
const drillRoutes = require("./routes/drills");
const { createLegalDocumentHandler } = require("./services/legalDocuments");

function createApp(overrides = {}) {
  const app = express();
  const legal = {
    published: overrides.legalDocumentsPublished ?? config.legalDocumentsPublished,
    operatorName: overrides.legalOperatorName ?? config.legalOperatorName,
    contactEmail: overrides.legalContactEmail ?? config.legalContactEmail,
    effectiveDate: overrides.legalEffectiveDate ?? config.legalEffectiveDate,
    infrastructureProvider:
      overrides.legalInfrastructureProvider ?? config.legalInfrastructureProvider,
    dataRegion: overrides.legalDataRegion ?? config.legalDataRegion,
    backupRetentionDays:
      overrides.legalBackupRetentionDays ?? config.legalBackupRetentionDays,
  };
  const publicDir = overrides.legalPublicDir ?? path.join(__dirname, "..", "public");

  app.disable("x-powered-by");
  app.use(cors());
  app.use(express.json({ limit: "2mb" }));

  app.get("/health", (_req, res) => res.json({ status: "ok" }));

  // Incomplete templates must never look like published policies. These routes return
  // 503 until every production fact below is configured and publishing is enabled.
  app.get(["/privacy", "/privacy/"], createLegalDocumentHandler("privacy", publicDir, legal));
  app.get(["/terms", "/terms/"], createLegalDocumentHandler("terms", publicDir, legal));
  app.get(["/support", "/support/"], createLegalDocumentHandler("support", publicDir, legal));
  app.get("/legal.css", (_req, res, next) => {
    if (!legal.published) return res.status(404).end();
    return res.sendFile(path.join(publicDir, "legal.css"), (error) => {
      if (error) next(error);
    });
  });

  // Different accounts may use identical URLs, including the same avatar revision.
  app.use(["/auth", "/user", "/training-sessions", "/angle-tests", "/custom-formations"], (_req, res, next) => {
    res.set("Cache-Control", "no-store");
    next();
  });
  app.use("/auth", authRoutes);
  app.use("/user", userRoutes);
  app.use("/training-sessions", trainingSessionRoutes);
  app.use("/angle-tests", angleTestRoutes);
  app.use("/custom-formations", require("./routes/customFormation"));
  app.use("/drills", drillRoutes);

  // Express's default 404 page includes the requested path, which may contain identifiers.
  app.use((_req, res) => {
    res.set("Cache-Control", "no-store").status(404).json({ message: "请求的内容不存在" });
  });

  app.use((err, _req, res, _next) => {
    // Parser and database errors can contain bodies, identifiers or query values.
    const status = Number.isInteger(err.status) && err.status >= 400 && err.status <= 599
      ? err.status : 500;
    console.error({ event: "api-request-failed", status });
    if (res.headersSent) return res.destroy();
    const message = {
      400: "请求格式无效", 401: "请重新登录", 403: "当前操作不允许",
      404: "请求的内容不存在", 409: "数据已变化，请重试", 413: "请求内容过大",
      415: "不支持此内容格式", 422: "请检查提交的内容", 429: "请稍后重试",
    }[status] || "服务暂时不可用，请稍后重试";
    res.set("Cache-Control", "no-store").status(status).json({ message });
  });

  return app;
}

function listenForAPI(app, port, mode = process.env.NODE_ENV) {
  // Only explicit local development may serve devices directly over the LAN.
  return mode === "development" ? app.listen(port) : app.listen(port, "127.0.0.1");
}

module.exports = { createApp, listenForAPI };
