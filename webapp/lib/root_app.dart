import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:form_builder_validators/localization/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:protos_weebi/protos_weebi_io.dart' show FenceServiceClient, UserId;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_admin/core/routing/bridge_auth_redirect.dart';
import 'package:web_admin/core/services/auth_service.dart';
import 'package:web_admin/core/session/session_bootstrap.dart';
import 'package:web_admin/environment.dart';
import 'package:web_admin/app_router.dart';
import 'package:web_admin/generated/l10n.dart';
import 'package:web_admin/grpc/auth_interceptor.dart';
import 'package:web_admin/grpc/log_interceptor.dart';
import 'package:web_admin/grpc/server.dart';
import 'package:web_admin/grpc/unauthenticated_interceptor.dart';
import 'package:web_admin/providers/app_preferences_provider.dart';
import 'package:web_admin/providers/current_user_provider.dart';
import 'package:web_admin/providers/shared_prefs_auth_service.dart';
import 'package:web_admin/providers/server.dart';
import 'package:web_admin/providers/freemium_dump_quota_gate.dart';
import 'package:web_admin/providers/operational_license_gate.dart';
import 'package:web_admin/providers/session_recovery.dart';
import 'package:web_admin/providers/tickets_boutique_cache.dart';
import 'package:web_admin/providers/user_data_provider.dart';
import 'package:web_admin/utils/app_focus_helper.dart';

import 'package:accesses_weebi/accesses_weebi.dart' show AccessProvider;
import 'package:auth_weebi/auth_weebi.dart'
    show
        AccessTokenObject,
        AccessTokenProvider,
        AuthServiceAbstract,
        PermissionProvider,
        PersistedTokenProvider;
import 'package:boutiques_weebi/boutiques_weebi.dart' show BoutiqueProvider;
import 'package:devices_weebi/devices_weebi.dart' show DeviceProvider;
import 'package:users_weebi/users_weebi.dart'
    show FenceServiceClientProviderV2, UserProvider;

import 'core/theme/themes.dart';

class RootApp extends StatefulWidget {
  const RootApp({super.key});

  @override
  State<RootApp> createState() => _RootAppState();
}

void _setDeviceProviderPermissions(
    BuildContext context, DeviceProvider deviceProvider) {
  try {
    final permissions = context.read<PermissionProvider>().userPermissions;
    deviceProvider.setUserPermissions(permissions);
  } catch (_) {
    // Token empty or invalid - permissions will stay unset
  }
}

class _RootAppState extends State<RootApp> {
  GoRouter? _appRouter;

  Future<bool>? _future;

  Future<bool> _getScreenDataAsync(
      AppPreferencesProvider appPreferencesProvider,
      UserDataProvider userDataProvider,
      SharedPreferences sharedPrefs,
      FenceServiceClient fenceClient) async {
    await appPreferencesProvider.loadAsync(sharedPrefs);
    await userDataProvider.loadAsync();
    if (!hasBridgeToken(Uri.base)) {
      await SessionBootstrap.restore(
        userDataProvider: userDataProvider,
        isBffMode: Config.isBffMode,
        refreshSession: () async {
          final tokens = await AuthService().authenticateWithRefreshToken();
          return SessionRestoreResult(sessionId: tokens.sessionId);
        },
        probeLiveSession: () async {
          await fenceClient.readOneUser(
            UserId(),
            options: authenticatedCallOptions(),
          );
        },
        isDeadSession: SessionRecoveryBinding.instance.isUnauthenticated,
      );
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // consider reviewing
        ChangeNotifierProvider(create: (context) => UserDataProvider()),
        ChangeNotifierProvider(
          create: (_) {
            final gate = OperationalLicenseGateNotifier();
            OperationalLicenseGateBinding.instance.attach(gate);
            return gate;
          },
        ),
        ChangeNotifierProvider(
          create: (_) {
            final gate = FreemiumDumpQuotaNotifier();
            FreemiumDumpQuotaBinding.instance.attach(gate);
            return gate;
          },
        ),

        /// locale and dark mode
        ChangeNotifierProvider(create: (context) => AppPreferencesProvider()),

        Provider<AuthServiceAbstract>(create: (_) => SharedPrefsAuthService()),
        ProxyProvider<AuthServiceAbstract,
            PersistedTokenProvider<AuthServiceAbstract>>(
          update: (context, auth, previous) =>
              previous ?? PersistedTokenProvider(auth),
        ),

        ChangeNotifierProxyProvider<UserDataProvider, AccessTokenProvider>(
          create: (context) => AccessTokenProvider(AccessTokenObject()),
          update: (context, userData, accessProvider) {
            if (userData.accessToken != accessProvider!.accessToken) {
              accessProvider.accessToken = userData.accessToken;
            }
            return accessProvider;
          },
        ),

        //
        ChangeNotifierProxyProvider<AccessTokenProvider,
            ArticleServiceClientProvider>(
          create: (BuildContext context) => ArticleServiceClientProvider(
              GrpcWebClientChannelWeebi().clientChannel,
              context.read<AccessTokenProvider>().accessToken),
          update: (
            BuildContext context,
            AccessTokenProvider accessTokenProvider,
            ArticleServiceClientProvider? provider2,
          ) =>
              provider2!..serviceClient = accessTokenProvider.accessToken,
        ),
        ChangeNotifierProxyProvider<AccessTokenProvider,
            ContactServiceClientProvider>(
          create: (BuildContext context) => ContactServiceClientProvider(
              GrpcWebClientChannelWeebi().clientChannel,
              context.read<AccessTokenProvider>().accessToken),
          update: (
            BuildContext context,
            AccessTokenProvider accessTokenProvider,
            ContactServiceClientProvider? provider2,
          ) =>
              provider2!..serviceClient = accessTokenProvider.accessToken,
        ),
        ChangeNotifierProxyProvider<AccessTokenProvider,
            FenceServiceClientProviderV2>(
          create: (BuildContext context) {
            final channel = GrpcWebClientChannelWeebi().clientChannel;
            FenceServiceClient createFenceClient(String token) =>
                FenceServiceClient(
                  channel,
                  options: callOptions,
                  interceptors: [
                    AuthInterceptor(token, isBffMode: Config.isBffMode),
                    UnauthenticatedInterceptor(),
                    RequestLogInterceptor(),
                  ],
                );
            return FenceServiceClientProviderV2(
              createFenceClient,
              context.read<AccessTokenProvider>().accessToken,
            );
          },
          update: (
            BuildContext context,
            AccessTokenProvider accessTokenProvider,
            FenceServiceClientProviderV2? provider2,
          ) =>
              provider2!..updateToken(accessTokenProvider.accessToken),
        ),
        ChangeNotifierProxyProvider<AccessTokenProvider,
            TicketServiceClientProvider>(
          create: (BuildContext context) => TicketServiceClientProvider(
              GrpcWebClientChannelWeebi().clientChannel,
              context.read<AccessTokenProvider>().accessToken),
          update: (
            BuildContext context,
            AccessTokenProvider accessTokenProvider,
            TicketServiceClientProvider? provider2,
          ) =>
              provider2!..serviceClient = accessTokenProvider.accessToken,
        ),
        ChangeNotifierProxyProvider<AccessTokenProvider,
            BillingServiceClientProvider>(
          create: (BuildContext context) => BillingServiceClientProvider(
              GrpcWebClientChannelWeebi().clientChannel,
              context.read<AccessTokenProvider>().accessToken),
          update: (
            BuildContext context,
            AccessTokenProvider accessTokenProvider,
            BillingServiceClientProvider? provider2,
          ) =>
              provider2!..serviceClient = accessTokenProvider.accessToken,
        ),
        ChangeNotifierProxyProvider<AccessTokenProvider,
            StatsServiceClientProvider>(
          create: (BuildContext context) => StatsServiceClientProvider(
              GrpcWebClientChannelWeebi().clientChannel,
              context.read<AccessTokenProvider>().accessToken),
          update: (
            BuildContext context,
            AccessTokenProvider accessTokenProvider,
            StatsServiceClientProvider? provider2,
          ) =>
              provider2!..serviceClient = accessTokenProvider.accessToken,
        ),
        ChangeNotifierProxyProvider2<FenceServiceClientProviderV2, UserDataProvider,
            CurrentUserProvider>(
          create: (context) => CurrentUserProvider(
            context.read<FenceServiceClientProviderV2>().fenceServiceClient,
          ),
          update: (context, fenceProvider, userData, previous) {
            final provider = previous ??
                CurrentUserProvider(fenceProvider.fenceServiceClient);

            final clientChanged = provider.fenceServiceClient !=
                fenceProvider.fenceServiceClient;

            if (clientChanged) {
              provider.fenceServiceClient = fenceProvider.fenceServiceClient;
            }

            // Trigger load on initial creation OR when client changes OR when user data changes, if logged in
            if (userData.isUserLoggedIn()) {
              final shouldLoad = previous == null ||
                  clientChanged ||
                  (provider.user == null &&
                      !provider.isLoading &&
                      provider.error == null);

              if (shouldLoad) {
                // Use microtask to avoid notifying during build
                Future.microtask(() => provider.load(force: clientChanged));
              }
            }

            return provider;
          },
        ),
        ChangeNotifierProxyProvider2<AccessTokenProvider,
            CurrentUserProvider, PermissionProvider>(
          create: (context) => PermissionProvider(
            context.read<AccessTokenProvider>(),
          ),
          update: (context, accessToken, currentUser, permissionProvider) {
            final provider = permissionProvider!;
            if (currentUser.user != null) {
              provider.updateBffPermissions(currentUser.permissions);
            }
            return provider;
          },
        ),
        ChangeNotifierProxyProvider2<FenceServiceClientProviderV2, UserDataProvider,
            BoutiqueProvider>(
          create: (context) => BoutiqueProvider(
            context.read<FenceServiceClientProviderV2>().fenceServiceClient,
          ),
          update: (context, fenceProvider, userData, previous) {
            final provider = (previous != null &&
                    previous.fenceServiceClient ==
                        fenceProvider.fenceServiceClient)
                ? previous
                : BoutiqueProvider(fenceProvider.fenceServiceClient);

            if (userData.isUserLoggedIn() && provider.allBoutiques.isEmpty) {
              Future.microtask(() => provider.loadChains());
            }
            return provider;
          },
        ),
        ChangeNotifierProxyProvider2<FenceServiceClientProviderV2,
            UserDataProvider, TicketsBoutiqueCache>(
          create: (context) => TicketsBoutiqueCache(
            context.read<FenceServiceClientProviderV2>().fenceServiceClient,
          ),
          update: (context, fenceProvider, userData, previous) {
            final cache = (previous != null &&
                    // ignore: invalid_use_of_protected_member
                    previous.allIds.isNotEmpty)
                ? previous
                : TicketsBoutiqueCache(fenceProvider.fenceServiceClient);

            if (userData.isUserLoggedIn()) {
              Future.microtask(() => cache.loadIfNeeded());
            }
            return cache;
          },
        ),
        ChangeNotifierProxyProvider2<FenceServiceClientProviderV2,
            UserDataProvider, UserProvider>(
          create: (context) => UserProvider(
            context.read<FenceServiceClientProviderV2>().fenceServiceClient,
          ),
          update: (context, fenceProvider, userData, previous) {
            final provider =
                previous ?? UserProvider(fenceProvider.fenceServiceClient);
            if (userData.isUserLoggedIn() && provider.users.isEmpty) {
              Future.microtask(() => provider.loadUsers());
            }
            return provider;
          },
        ),
        ChangeNotifierProxyProvider2<UserProvider, BoutiqueProvider,
            AccessProvider>(
          create: (context) => AccessProvider(
            userProvider: context.read<UserProvider>(),
            boutiqueProvider: context.read<BoutiqueProvider>(),
          ),
          update: (context, userProvider, boutiqueProvider, previous) {
            if (previous != null) return previous;
            final provider = AccessProvider(
              userProvider: userProvider,
              boutiqueProvider: boutiqueProvider,
            );
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<FenceServiceClientProviderV2,
            DeviceProvider>(
          create: (context) {
            final dp = DeviceProvider(
              context.read<FenceServiceClientProviderV2>().fenceServiceClient,
              useServerPermissions: Config.isBffMode,
            );
            _setDeviceProviderPermissions(context, dp);
            return dp;
          },
          update: (context, fenceProvider, previous) {
            if (previous != null) {
              _setDeviceProviderPermissions(context, previous);
              return previous;
            }
            final dp = DeviceProvider(
              fenceProvider.fenceServiceClient,
              useServerPermissions: Config.isBffMode,
            );
            _setDeviceProviderPermissions(context, dp);
            return dp;
          },
        ),
      ],
      child: Builder(
        builder: (context) {
          SessionRecoveryBinding.instance.attach(
            SessionRecoveryCoordinator(
              userDataProvider: context.read<UserDataProvider>(),
              accessTokenProvider: context.read<AccessTokenProvider>(),
              persistedTokenProvider:
                  context.read<PersistedTokenProvider<AuthServiceAbstract>>(),
              currentUserProvider: context.read<CurrentUserProvider>(),
              boutiqueProvider: context.read<BoutiqueProvider>(),
              ticketsBoutiqueCache: context.read<TicketsBoutiqueCache>(),
            ),
          );

          return GestureDetector(
            onTap: () {
              // Tap anywhere to dismiss soft keyboard.
              AppFocusHelper.instance.requestUnfocus();
            },
            child: FutureBuilder<bool>(
              initialData: null,
              future: (_future ??= _getScreenDataAsync(
                  context.read<AppPreferencesProvider>(),
                  context.read<UserDataProvider>(),
                  context.read<SharedPreferences>(),
                  context
                      .read<FenceServiceClientProviderV2>()
                      .fenceServiceClient)),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data!) {
                  return Consumer<AppPreferencesProvider>(
                    builder: (context, provider, child) {
                      _appRouter ??= appRouter(context.read<UserDataProvider>(),
                          context.read<PermissionProvider>());

                      return MaterialApp.router(
                        debugShowCheckedModeBanner: false,
                        routeInformationProvider:
                            _appRouter!.routeInformationProvider,
                        routeInformationParser:
                            _appRouter!.routeInformationParser,
                        routerDelegate: _appRouter!.routerDelegate,
                        supportedLocales: Lang.delegate.supportedLocales,
                        localizationsDelegates: const [
                          Lang.delegate,
                          GlobalMaterialLocalizations.delegate,
                          GlobalWidgetsLocalizations.delegate,
                          GlobalCupertinoLocalizations.delegate,
                          FormBuilderLocalizations.delegate,
                        ],
                        locale: provider.locale,
                        onGenerateTitle: (context) => 'Weebi',
                        theme: AppThemeData.instance.light(),
                        darkTheme: AppThemeData.instance.dark(),
                        themeMode: provider.themeMode,
                      );
                    },
                  );
                }

                return const SizedBox.shrink();
              },
            ),
          );
        },
      ),
    );
  }
}
