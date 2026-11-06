package markit_kit.workspace

import std.collection.HashMap
import std.sync.Mutex
import markit.plugins.standard.inline.link.LinkConfig
import markit_kit.models.{GlobalContext, RenderConfig, SiteStructure, SummaryConfig, SummaryOptions, SummaryMenu}

// Own the top-level mutable containers. Navigation/index object graphs remain
// the caller's project-owned instances; unknown FileTree subclasses are never
// copied or replaced with a generic surrogate.
public class WorkspaceContextValues {
    public let currentLanguage: String
    private let languages: Array<String>
    public prop availableLanguages: Array<String> { get() { return languages.clone() } }
    public let linkConfig: ?LinkConfig
    public let renderConfig: ?RenderConfig
    public let siteStructure: ?SiteStructure
    public let summaryConfig: ?SummaryConfig
    public let summaryOptions: ?SummaryOptions
    private let menus: Array<SummaryMenu>
    public prop summaryMenus: Array<SummaryMenu> { get() { return menus.clone() } }
    private let owners: HashMap<String, Int64>
    public prop summaryPageOwners: HashMap<String, Int64> { get() { return copyContextOwners(owners) } }
    public let baseUrl: ?String
    public let parallelJobs: Int64
    public let assetRoot: String
    public let renderOnlyFile: ?String
    public let previewStream: Bool
    public WorkspaceContextValues(
        currentLanguage!: String = "", availableLanguages!: Array<String> = [],
        linkConfig!: ?LinkConfig = None, renderConfig!: ?RenderConfig = None,
        siteStructure!: ?SiteStructure = None, summaryConfig!: ?SummaryConfig = None,
        summaryOptions!: ?SummaryOptions = None, summaryMenus!: Array<SummaryMenu> = [],
        summaryPageOwners!: HashMap<String, Int64> = HashMap<String, Int64>(),
        baseUrl!: ?String = None, parallelJobs!: Int64 = 1, assetRoot!: String = "",
        renderOnlyFile!: ?String = None, previewStream!: Bool = false
    ) {
        this.currentLanguage = currentLanguage; languages = availableLanguages.clone()
        this.linkConfig = linkConfig; this.renderConfig = renderConfig; this.siteStructure = siteStructure
        this.summaryConfig = summaryConfig; this.summaryOptions = summaryOptions; menus = summaryMenus.clone()
        owners = copyContextOwners(summaryPageOwners); this.baseUrl = baseUrl; this.parallelJobs = parallelJobs
        this.assetRoot = assetRoot; this.renderOnlyFile = renderOnlyFile; this.previewStream = previewStream
    }
}
private func copyContextOwners(source: HashMap<String, Int64>): HashMap<String, Int64> {
    let result = HashMap<String, Int64>(); for ((path, owner) in source) { result[path] = owner }; return result
}

// Only whole synchronous legacy operations enter this adapter. Normal source
// editing/render patches use instance document state, with no global gate.
public class WorkspaceLegacyContext {
    private static let gate = Mutex()
    public let values: WorkspaceContextValues
    public prop requiresSerializedLegacyCalls: Bool { get() { return true } }
    public WorkspaceLegacyContext(values: WorkspaceContextValues) { this.values = values }
    public static func capture(): WorkspaceContextValues {
        synchronized(gate) {
            return WorkspaceContextValues(currentLanguage: GlobalContext.currentLanguage,
                availableLanguages: GlobalContext.availableLanguages, linkConfig: GlobalContext.linkConfig,
                renderConfig: GlobalContext.renderConfig, siteStructure: GlobalContext.siteStructure,
                summaryConfig: GlobalContext.summaryConfig, summaryOptions: GlobalContext.summaryOptions,
                summaryMenus: GlobalContext.summaryMenus, summaryPageOwners: GlobalContext.summaryPageOwners,
                baseUrl: GlobalContext.baseUrl, parallelJobs: GlobalContext.parallelJobs, assetRoot: GlobalContext.assetRoot,
                renderOnlyFile: GlobalContext.renderOnlyFile, previewStream: GlobalContext.previewStream)
        }
    }
    private static func installFields(value: WorkspaceContextValues): Unit {
        GlobalContext.currentLanguage = value.currentLanguage
        GlobalContext.linkConfig = value.linkConfig; GlobalContext.renderConfig = value.renderConfig
        GlobalContext.siteStructure = value.siteStructure; GlobalContext.summaryConfig = value.summaryConfig
        GlobalContext.summaryOptions = value.summaryOptions; GlobalContext.baseUrl = value.baseUrl
        GlobalContext.parallelJobs = value.parallelJobs; GlobalContext.assetRoot = value.assetRoot
        GlobalContext.renderOnlyFile = value.renderOnlyFile; GlobalContext.previewStream = value.previewStream
    }
    private static func install(value: WorkspaceContextValues): Unit {
        // Prepare every allocating copy before touching process globals.
        let languages = value.availableLanguages; let menus = value.summaryMenus; let owners = value.summaryPageOwners
        installFields(value)
        GlobalContext.availableLanguages = languages; GlobalContext.summaryMenus = menus; GlobalContext.summaryPageOwners = owners
    }
    public func run<T>(action: () -> T): T {
        synchronized(gate) {
            let previous = capture()
            let languages = GlobalContext.availableLanguages; let menus = GlobalContext.summaryMenus
            let owners = GlobalContext.summaryPageOwners
            try { install(values); return action() }
            finally {
                // Restore the original references as well as all field values,
                // without allocating copies on the exceptional exit path.
                installFields(previous)
                GlobalContext.availableLanguages = languages; GlobalContext.summaryMenus = menus
                GlobalContext.summaryPageOwners = owners
            }
        }
    }
}
