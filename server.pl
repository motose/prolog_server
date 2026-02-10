:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/html_write)).
:- use_module(library(http/http_parameters)).
:- use_module(library(odbc)).

% --- サーバー起動 ---
start_server :-
    http_server(http_dispatch, [port(8097)]),
    format('~nProlog Search Server started on http://127.0.0.1:8097/~n'),
    thread_get_message(_).

% --- ルーティング ---
:- http_handler(root(.), search_handler, []).

% --- ハンドラ ---
search_handler(Request) :-
    % パラメータ取得 (q: 郵便番号, addr: 住所)
    http_parameters(Request, [
        q(Zip, [default('')]),
        addr(Addr, [default('')])
    ]),

    % DB検索実行
    perform_search(Zip, Addr, Rows),

    % ページ描画
    reply_html_page(
        [ title('Prolog 住所検索'),
          link([rel(icon), href('https://www.swi-prolog.org/icons/swipl.png'), type('image/png')]),
          \common_style
        ],
        [ \header_bar,
          div(class(container), [
              \search_forms(Zip, Addr),
              \render_results(Zip, Addr, Rows)
          ]),
          \common_scripts
        ]
    ).

% --- DB検索ロジック ---
perform_search('', '', []) :- !.
perform_search(Zip, Addr, Rows) :-
    setup_call_cleanup(
        odbc_connect(zipcode_dsn, Connection, []),
        (
            (   Zip \= ''
            ->  % 郵便番号：前方一致
                format(atom(SQL), 'SELECT zipcode, prefectures, city, town FROM zipcode WHERE zipcode LIKE "~w%" LIMIT 100', [Zip])
            ;   % 住所：全カラムを連結して部分一致
                format(atom(SQL), 'SELECT zipcode, prefectures, city, town FROM zipcode WHERE CONCAT(prefectures, city, town) LIKE "%~w%" LIMIT 100', [Addr])
            ),
            findall(row(Z, P, C, T), odbc_query(Connection, SQL, row(Z, P, C, T)), Rows)
        ),
        odbc_disconnect(Connection)
    ).

% --- UIコンポーネント (HTML構造) ---

header_bar -->
    html(div(class(header), [
        div([style('display:flex; align-items:center;')], [
            img([src('https://www.swi-prolog.org/icons/swipl.png'), style('height:40px;margin-right:15px;')], []),
            span([style('font-size:2rem; font-weight:bold;')], 'Prolog DB サービス')
        ]),
        div([style('display:flex; align-items:center;')], [
            % ボタンをロゴの左側に追加
            a([href('https://ja.wikipedia.org/wiki/Prolog'), target('_blank'), class('nav-btn')], 'Info'),
            a([href('/docs/readme.html'), class('nav-btn')], 'ReadMe'),
            img([src('https://sv1.etech21.net/assets/eTech21.png'), style('height:35px;margin-right:10px;')], []),
            span([style('font-size:1.5rem;color:#ccc;')], 'e-Tech21.net')
        ])
    ])).

search_forms(Zip, Addr) -->
    html(div(class('search-row'), [
        div(class(card), [
            h2('住所検索'),
            form([action('/'), method('GET')], [
                input([type(text), name(addr), placeholder('新宿区歌舞伎町'), value(Addr)], []),
                button([type(submit), class('search-btn')], '住所から調べる')
            ])
        ]),
        div(class(card), [
            h2('郵便番号検索'),
            form([action('/'), method('GET')], [
                input([type(text), name(q), placeholder('1600021'), maxlength(7), value(Zip)], []),
                button([type(submit), class('search-btn')], '番号から調べる')
            ])
        ])
    ])).

render_results('', '', _) --> !.
render_results(_, _, []) -->
    html(div(class(card), '該当なし')).
render_results(_, _, Rows) -->
    html(div(class(card), [
        h2('検索結果'),
        table([
            \render_rows(Rows)
        ])
    ])).

render_rows([]) --> [].
render_rows([row(Z, P, C, T)|Tail]) -->
    { atom_concat(P, C, Temp), atom_concat(Temp, T, FullAddr),
      sub_atom(Z, 0, 3, _, Z1), sub_atom(Z, 3, 4, _, Z2) },
    html(tr([
        td(span([style('font-family:monospace; font-weight:bold; color:#5e5086;')], ['〒', Z1, '-', Z2])),
        td(span([style('font-size:1.1rem;')], FullAddr)),
        td(div(class('btn-box'), [
            button([onclick(['openMap(\'', FullAddr, '\')']), class('action-btn maps-btn')], 'MAP'),
            button([onclick(['openAI(\'', FullAddr, '\')']), class('action-btn ai-btn')], 'AI')
        ]))
    ])),
    render_rows(Tail).

% --- スタイルとスクリプト ---
common_style -->
    html(style('
        body { margin: 0; font-family: sans-serif; background-color: #f0f2f5; }
        .header { background-color: #1a1a1a; color: white; padding: 0 20px; display: flex; align-items: center; justify-content: space-between; height: 65px; }
        .container { padding: 40px; max-width: 1000px; margin: 0 auto; }
        .search-row { display: flex; gap: 20px; margin-bottom: 20px; }
        .card { background: white; padding: 25px; border-radius: 8px; box-shadow: 0 4px 6px rgba(0,0,0,0.1); flex: 1; }
        .btn-box { display: flex; gap: 8px; justify-content: flex-end; }
        .action-btn { display: inline-flex; align-items: center; gap: 6px; padding: 8px 14px; border-radius: 6px; text-decoration: none; font-size: 13px; font-weight: bold; cursor: pointer; color: white; border: none; }
        .maps-btn { background-color: #ea4335; }
        .ai-btn { background-color: #10a37f; }
        
        /* ナビゲーションボタン用スタイル */
        .nav-btn {
            display: inline-flex;
            align-items: center;
            padding: 6px 16px;
            margin-right: 12px;
            border-radius: 20px;
            text-decoration: none;
            font-size: 13px;
            font-weight: bold;
            color: white;
            border: 1px solid rgba(255, 255, 255, 0.4);
            background-color: rgba(255, 255, 255, 0.1);
            transition: all 0.2s ease;
        }
        .nav-btn:hover {
            background-color: white;
            color: #007d9c;
            transform: translateY(-1px);
        }

        input[type="text"] { width: 100%; box-sizing: border-box; padding: 12px; border: 1px solid #ddd; border-radius: 4px; }
        button.search-btn {
            width: 100%; padding: 12px; background-color: #9d3e3a;
            color: white; border: none; border-radius: 4px; cursor: pointer; font-weight: bold; margin-top: 10px; transition: background-color 0.2s;
        }
        button.search-btn:hover { background-color: #7a2f2c; }
        table { width: 100%; border-collapse: collapse; margin-top: 20px; }
        td { border-bottom: 1px solid #eee; padding: 12px; vertical-align: middle; }
    ')).

common_scripts -->
    html(script('
        function openMap(addr) { window.open("https://www.google.com/maps/search/" + encodeURIComponent(addr), "_blank"); }
        function openAI(addr) { window.open("https://chatgpt.com/?q=" + encodeURIComponent(addr + " について詳しく教えて"), "_blank"); }
    ')).
