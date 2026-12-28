{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  allowedUsers = "618575437995442197,980636531565949019";
  bundledSkills = map (path: builtins.baseNameOf (builtins.dirOf path)) (
    builtins.filter (path: lib.hasSuffix "/SKILL.md" (toString path)) (
      lib.filesystem.listFilesRecursive (inputs.hermes-agent + /skills)
    )
  );
  # Bundled skills not listed here are disabled. github-* consolidated into
  # `github`, docx/xlsx/powerpoint into `microsoft-office`, and nano-pdf /
  # ocr-and-documents into `pdf`; `plan` and `touchdesigner-mcp` were dropped.
  curateSkills = enabled: { disabled = lib.subtractLists enabled bundledSkills; };
  enabledSkills = [
    "architecture-diagram"
    "arxiv"
    "ascii-video"
    "baoyu-infographic"
    "claude-design"
    "codebase-inspection"
    "codex"
    "computer-use"
    "github"
    "grounded-citations"
    "hermes-agent"
    "humanizer"
    "manim-video"
    "maps"
    "microsoft-office"
    "p5js"
    "pdf"
    "popular-web-designs"
    "requesting-code-review"
    "simplify-code"
    "songwriting-and-ai-music"
    "spike"
    "systematic-debugging"
    "test-driven-development"
    "xurl"
    "youtube-content"
  ];
  # Official optional skills, served read-only from the pinned release through
  # `skills.external_dirs` instead of runtime `hermes skills install`.
  optionalSkills = [
    "creative/ascii-art"
    "creative/comfyui"
    "creative/design-md"
    "creative/excalidraw"
    "creative/pretext"
    "creative/sketch"
    "media/gif-search"
    "media/songsee"
    "productivity/google-workspace"
    "research/blogwatcher"
    "research/llm-wiki"
    "research/research-paper-writing"
    "software-development/hermes-agent-skill-authoring"
    "software-development/node-inspect-debugger"
    "software-development/python-debugpy"
  ];
  optionalSkillsDir = pkgs.runCommandLocal "hermes-optional-skills" { } (
    lib.concatMapStringsSep "\n" (skill: ''
      mkdir -p "$out/${builtins.dirOf skill}"
      cp -r ${inputs.hermes-agent + "/optional-skills/${skill}"} "$out/${skill}"
    '') optionalSkills
  );
  skills = (curateSkills enabledSkills) // {
    external_dirs = [ "${optionalSkillsDir}" ];
  };
  # Profiles on this host collaborate through the shared Kanban board (named,
  # durable handoffs) and delegation (in-process subagents), the upstream
  # pattern for agents on one machine. A2A is reserved for remote peers.
  commonToolsets = [
    "browser"
    "clarify"
    "code_execution"
    "cronjob"
    "delegation"
    "file"
    "image_gen"
    "kanban"
    "memory"
    "session_search"
    "skills"
    "terminal"
    "todo"
    "tts"
    "video"
    "video_gen"
    "vision"
    "web"
  ];
  display = {
    interim_assistant_messages = false;
    memory_notifications = false;
    show_commentary = false;
    show_reasoning = false;
    tool_progress = "off";
  };
  model = {
    default = "gpt-6.3-astra";
    provider = "openai-codex";
  };
  cognition = {
    auxiliary.compression = {
      provider = "main";
      reasoning_effort = "low";
    };
    compression = {
      enabled = true;
      threshold = 0.85;
      target_ratio = 0.20;
      protect_last_n = 20;
      min_tail_user_messages = 3;
      in_place = true;
      micro_compact = false;
    };
    memory = {
      memory_enabled = true;
      user_profile_enabled = true;
      memory_char_limit = 2200;
      user_char_limit = 1375;
      write_approval = false;
    };
  };
  providers = {
    # The browser tool resolves Chromium from its own downloads unless this is
    # set; those generic Linux builds cannot run on NixOS.
    browser.executable_path = lib.getExe pkgs.chromium;
    context.engine = "compressor";
    image_gen = {
      provider = "fal";
      model = "fal-ai/gpt-image-2";
      use_gateway = false;
    };
    stt = {
      enabled = true;
      echo_transcripts = false;
      provider = "elevenlabs";
      language = "en";
      elevenlabs = {
        model_id = "scribe_v2";
        language_code = "eng";
        tag_audio_events = false;
        diarize = false;
      };
    };
    tts = {
      provider = "elevenlabs";
      elevenlabs.model_id = "eleven_multilingual_v2";
    };
    video_gen = {
      provider = "fal";
      model = "pixverse-v6";
    };
  };
  mcpServers = {
    xapi = {
      url = "https://api.x.com/mcp";
      enabled = true;
      connect_timeout = 30;
      timeout = 60;
      supports_parallel_tool_calls = true;
      headers.Authorization = "Bearer \${X_BEARER_TOKEN}";
      sampling.enabled = false;
      elicitation.enabled = false;
      tools = {
        include = [
          "get_news"
          "get_posts_by_id"
          "get_posts_by_ids"
          "get_posts_counts_recent"
          "get_posts_liking_users"
          "get_posts_quoted_posts"
          "get_posts_reposted_by"
          "get_trends_by_woeid"
          "get_users_by_id"
          "get_users_by_username"
          "get_users_by_usernames"
          "get_users_mentions"
          "get_users_posts"
          "get_users_timeline"
          "search_news"
          "search_posts_all"
          "search_users"
        ];
        prompts = false;
        resources = false;
      };
    };
    xdocs = {
      url = "https://docs.x.com/mcp";
      enabled = true;
      connect_timeout = 30;
      timeout = 60;
      supports_parallel_tool_calls = true;
      sampling.enabled = false;
      elicitation.enabled = false;
      tools = {
        include = [
          "get_page_x"
          "search_x"
        ];
        prompts = false;
        resources = false;
      };
    };
    # Zillow's own server: public, unauthenticated, and read-only.
    zillow = {
      url = "https://mcp.zillow.com/api/v2";
      enabled = true;
      connect_timeout = 30;
      timeout = 60;
      supports_parallel_tool_calls = true;
      sampling.enabled = false;
      elicitation.enabled = false;
      tools = {
        include = [
          "calculateHomeAffordability"
          "get_rent_zestimate"
          "get_zestimate"
          "get_zestimate_history"
          "get_zestimate_info"
          "interestRateMortgagePaymentSimulator"
          "zillow_city_neighborhood_real_estate_information"
          "zillow_property_details_by_address_or_name"
          "zillow_property_search"
        ];
        prompts = false;
        resources = false;
      };
    };
  };
  # One multiplexed gateway now carries both profiles (previously 2 x 2G).
  resources = {
    CPUQuota = "200%";
    MemoryHigh = "3G";
    MemoryMax = "4G";
    TasksMax = 1024;
  };
in
{
  # Hermes otherwise downloads its own tool binaries (Chromium, node, ffmpeg,
  # ripgrep) into ~/.hermes/tools, and those generic Linux builds cannot run
  # on NixOS. Provide them from nixpkgs on the service PATH instead.
  services.hermes-agent.extraPackages = [
    pkgs.binutils
    pkgs.chromium
    pkgs.ffmpeg
    pkgs.nodejs
    pkgs.pnpm
    pkgs.ripgrep
    pkgs.xurl
  ];

  age.secrets.hermes-providers-environment = {
    file = ../hermes-providers.env.age;
    owner = "hermes";
    group = "hermes";
    mode = "0440";
  };

  age.secrets.hermes-xmcp-environment = {
    file = ../hermes-xmcp.env.age;
    owner = "hermes";
    group = "hermes";
    mode = "0440";
  };

  _module.args.hermesShared = {
    inherit
      allowedUsers
      cognition
      commonToolsets
      display
      mcpServers
      model
      providers
      resources
      skills
      ;
    package = inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system}.default;
    opusLibraryPath = lib.makeLibraryPath [ pkgs.libopus ];
    providersEnvironmentFile = config.age.secrets.hermes-providers-environment.path;
    xmcpEnvironmentFile = config.age.secrets.hermes-xmcp-environment.path;
  };
}
