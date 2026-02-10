:- use_module(library(odbc)).

% 1. 先頭1レコードを表示する述語
test_1 :-
    % odbc.ini で定義した DSN 名で接続
    odbc_connect(zipcode_dsn, Connection, []),
    
    % SQL実行 (単一取得)
    (   odbc_query(Connection, 'SELECT zipcode, prefectures, city, town FROM zipcode LIMIT 1', Row)
    ->  format('~n--- First Record ---~n~w~n', [Row])
    ;   writeln('データが見つかりませんでした。')
    ),
    
    % 切断
    odbc_disconnect(Connection).

% 2. 10レコードを表示する述語
test_10 :-
    odbc_connect(zipcode_dsn, Connection, []),
    writeln('~n--- Top 10 Records ---'),
    
    % findall(取得したい形, クエリ, 格納先リスト)
    findall(R, odbc_query(Connection, 'SELECT zipcode, prefectures, city, town FROM zipcode LIMIT 10', R), Rows),
    
    % リストの中身を一つずつ表示
    print_rows(Rows),
    
    odbc_disconnect(Connection).

% リストを再帰的に回す「ルール」
print_rows([]).             % リストが空なら終了
print_rows([Row|Tail]) :-   % 先頭(Row)を取り出して表示し、残り(Tail)を再帰
    format('Data: ~w~n', [Row]),
    print_rows(Tail).
