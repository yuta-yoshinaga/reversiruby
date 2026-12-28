var reversiSetting = new ReversiSetting();
var storage = localStorage;

// *** 画面を置くサイトごとの違い。Reversi.start の第 2 引数で変えられる *** //
var siteOptions = {
    url: './FrontController', // 命令の送り先
    assets: './', // css/theme がある場所
    storage: 'go', // 保存する名前の末尾
    headers: {}, // 命令に付けるヘッダー
    para: 'json', // 設定の送り方（json: JSON の文字列、fields: フォームの項目）
    dialect: 'current', // 応答と設定の項目名（current、legacy）
    features: ['resume', 'redraw', 'undo', 'Moves', 'GameResult'] // サーバーが対応しているもの
};

function can(feature) {
    return siteOptions.features.indexOf(feature) >= 0;
}

// *** 設定をサーバーの形にする。legacy の項目名は mMode など *** //
function settingToSend(setting) {
    var para = setting;
    if (siteOptions.dialect == 'legacy') {
        para = {};
        Object.keys(setting).forEach(function(key) { para['m' + key] = setting[key]; });
    }
    return siteOptions.para == 'fields' ? para : $.stringify(para);
}

// *** 応答からイベントの一覧を取り出す *** //
function eventsOf(response) {
    if (siteOptions.dialect != 'legacy') return response.Callbacks.Funcs;
    var funcs = response.callbacks.funcs || []; // 一覧か、"0" から始まる番号の付いたオブジェクト。空なら無いこともある
    var events = [];
    Object.keys(funcs).forEach(function(key) {
        var event = { Function: funcs[key].func };
        for (var i = 1; i <= 5; i++) {
            var value = funcs[key]['param' + i];
            event['Param' + i] = value == null ? '' : String(value);
        }
        // 終局の合図は題名だけ。プレイヤーが空の結果は、戦績に数えない
        if (event.Function == 'ViewMsgDlg' && event.Param1 == 'ゲーム終了') events.push({ Function: 'GameResult' });
        events.push(event);
    });
    return events;
}

var Reversi = {
    // *** element の中に画面を作って始める。1 ページに 1 つだけ *** //
    start: function(element, options) {
        $.extend(siteOptions, options);
        $(element).html(REVERSI_MARKUP);
        if (!can('Moves')) $('#mRecord').prevAll().remove();
        if (!can('GameResult')) $('#mRecord').prev('hr').addBack().nextAll().addBack().remove();
        $(startPage);
        $(window).on('load', set_masu_size_squer);
    }
};

function startPage() {
    var sending = false; // 応答待ち
    var drawing = false; // 応答の描画中
    var gameReady = false; // サーバーで画面の設定の対局が始まっている
    var boardStale = false; // 応答を受け取れず、盤が古いかもしれない
    // 対局の始め方（resume: 続きがあれば再開、setSetting: 新しい対局）
    // 新しい対局を始められないまま再読み込みしても、前の対局に戻さない
    var startCommand = can("resume") && !sessionStorage.getItem("newGame") ? "resume" : "setSetting";
    var startAgain = false; // 応答を待ってから対局を始める
    var timers = [];
    var resultCounted = false; // この対局の結果を戦績に数えた

    function callbacks(obj, undone) {
        var wait_time = 0;
        var result = findResult(obj);
        drawing = true;
        Object.keys(obj).forEach(function(key) {
            if (obj[key].Function == "Wait") {
                wait_time += Number(obj[key].Param1);
            }
            timers.push(setTimeout(function(param) {
                if (param.Function == "ViewMsgDlg") {
                    if (result && param.Param1) showResult(param.Param1, param.Param2, result);
                    else viewMsgDlg(param.Param1, param.Param2, 3000);
                } else if (param.Function == "Moves") {
                    showMoves(param.Param1);
                    // 押せなくなったボタンに残ると、キー操作の位置が失われる
                    if (!param.Param2 && $('.undo').is(':focus')) $('.square-wrapper[tabindex="0"]').focus();
                    $('.undo').prop('disabled', !param.Param2);
                } else if (param.Function == "LastMove") {
                    markLastMove(param.Param1, param.Param2, undone);
                } else if (param.Function == "DrawSingle") {
                    drawSingle(param.Param1, param.Param2, param.Param3, param.Param4, param.Param5);
                } else if (param.Function == "CurColMsg") {
                    curColMsg(param.Param1);
                } else if (param.Function == "CurStsMsg") {
                    curStsMsg(param.Param1);
                }
            }, wait_time, obj[key]));
        });
        timers.push(setTimeout(stopDrawing, wait_time));
    }

    function findResult(funcs) {
        return funcs.filter(function(param) { return param.Function == "GameResult"; })[0];
    }

    function stopDrawing() {
        timers.forEach(clearTimeout);
        timers = [];
        drawing = false;
    }

    function send(data, onSuccess, onFail) {
        sending = true;
        var notice = setTimeout(function() {
            $('.net_msg').show();
        }, 500);
        $.ajax({
            url: siteOptions.url,
            type: 'POST',
            dataType: 'json',
            timeout: 90000, // 停止中のサーバーは起動に時間がかかる
            headers: siteOptions.headers,
            data: data,
        }).always(function() {
            clearTimeout(notice);
            $('.net_msg').hide();
            sending = false;
        }).done(function(response) {
            $('.game_msg.connection').remove();
            var events = eventsOf(response);
            // 描画の前や途中でリセットしても数える。描き直しで同じ結果が届いても、数えるのは 1 回だけ
            var result = findResult(events);
            if (result && !resultCounted) {
                resultCounted = true;
                countResult(result);
            }
            if (startAgain) startGame();
            else onSuccess(events);
        }).fail(function(jqXHR) {
            if (startAgain) startGame();
            else onFail(jqXHR);
        });
    }

    function connectionError() {
        $('.game_msg.connection').remove();
        viewMsgDlg('通信エラー', '通信に失敗しました。盤を押すと、もう一度つなぎます。', 0).addClass('connection');
    }

    function newGame() {
        startCommand = "setSetting";
        sessionStorage.setItem("newGame", "1");
        startGame();
    }

    // *** 画面の設定で対局を始める *** //
    function startGame() {
        stopDrawing();
        $('.game_msg').remove();
        gameReady = false;
        startAgain = sending;
        if (sending) return;
        send({ func: startCommand, para: settingToSend(reversiSetting) }, function(events) {
            gameReady = true;
            sessionStorage.removeItem("newGame");
            boardStale = false;
            resultCounted = false;
            callbacks(events);
        }, connectionError);
    }

    // *** サーバーに対局が残っていないので、同じ設定で始め直す *** //
    function gameLost() {
        var focused = $('.square-wrapper:focus');
        var at = focused.length ? [focused.data('y'), focused.data('x')] : null;
        appInit();
        if (at) squareAt(at[0], at[1]).focus();
        newGame();
        viewMsgDlg('対局が切れました', 'サーバーに対局が残っていないため、同じ設定で新しい対局を始めます。', 10000);
    }

    // *** legacy のサーバーは対局が切れても知らせない。置けるはずのマスを断られたら、切れている *** //
    function refusedLegalMove(data, events) {
        return siteOptions.dialect == 'legacy' && data.func == 'reversiPlay' &&
            Number(squareAt(data.y, data.x).data('drawn')[3]) > 0 &&
            events.some(function(event) { return event.Function == 'ViewMsgDlg' && event.Param1 == 'エラー'; });
    }

    // *** 対局を進める（手を打つ、待ったをする） *** //
    function command(data) {
        if (sending || drawing) return;
        if (!gameReady) {
            startGame();
            return;
        }
        if (boardStale && !can("redraw")) {
            newGame();
            viewMsgDlg('通信が切れました', '対局の続きが分からないため、同じ設定で新しい対局を始めます。', 10000);
            return;
        }
        // 応答だけが失われた手はサーバーで進んでいるので、先に盤を描き直す
        var sent = boardStale ? { func: "redraw" } : data;
        send(sent, function(events) {
            boardStale = false;
            if (refusedLegalMove(sent, events)) gameLost();
            else callbacks(events, sent.func == "undo");
        }, function(jqXHR) {
            if (jqXHR.status == 409) {
                gameLost();
            } else {
                boardStale = true;
                connectionError();
            }
        });
    }

    jQuery('.minicolor').each(function() {
        //
        // Dear reader, it's actually very easy to initialize MiniColors. For example:
        //
        //  jQuery(selector).minicolors();
        //
        // The way I've done it below is just for the demo, so don't get confused
        // by it. Also, data- attributes aren't supported at this time...they're
        // only used for this demo.
        //
        jQuery(this).minicolors({
            control: jQuery(this).attr('data-control') || 'hue',
            defaultValue: jQuery(this).attr('data-defaultValue') || '',
            inline: jQuery(this).attr('data-inline') === 'true',
            letterCase: jQuery(this).attr('data-letterCase') || 'lowercase',
            opacity: jQuery(this).attr('data-opacity'),
            position: jQuery(this).attr('data-position') || 'bottom left',
            theme: 'bootstrap'
        });
    });
    // storage.clear();
    var lReversiSetting = storage.getItem('appSetting-' + siteOptions.storage);
    if (lReversiSetting != null) reversiSetting = JSON.parse(lReversiSetting);
    else storage.setItem('appSetting-' + siteOptions.storage, JSON.stringify(reversiSetting));
    setColors(reversiSetting, reversiSetting, new ReversiSetting());
    // *** 設定値をメニューに反映 *** //
    set_menu_ui(reversiSetting);
    set_theme(reversiSetting.Theme);
    showRecord();
    $('.game_msgs').on('click', '.close', function() {
        $(this).parent().remove();
    });
    // *** マスを用意 *** //
    appInit();
    startGame();
    // *** 対局の途中か。最初の 4 個より石が多ければ、手が進んでいる *** //
    function playing() {
        // 最初の応答が来るまでは、続きの対局があるかもしれない
        if (!gameReady) return startCommand == "resume";
        return !resultCounted && $('.stone_black, .stone_white').length > 4;
    }
    // *** クリックイベント *** //
    $('.reversi_field').on('click', '.square-wrapper', function() {
        var curX = $(this).data('x');
        var curY = $(this).data('y');
        command({ func: "reversiPlay", y: curY, x: curX });
    });
    // *** 盤のキー操作。Tab で止まるのは、最後にいた 1 マスだけ *** //
    $('.reversi_field').on('focus', '.square-wrapper', function() {
        $('.square-wrapper[tabindex="0"]').attr('tabindex', -1);
        $(this).attr('tabindex', 0);
    }).on('keydown', '.square-wrapper', function(e) {
        if (e.ctrlKey || e.altKey || e.metaKey) return;
        var y = $(this).data('y');
        var x = $(this).data('x');
        var last = reversiSetting.MasuCnt - 1;
        var target = {
            ArrowUp: [y - 1, x], ArrowDown: [y + 1, x], ArrowLeft: [y, x - 1], ArrowRight: [y, x + 1],
            Home: [y, 0], End: [y, last]
        }[e.key];
        if (target) squareAt(target[0], target[1]).focus();
        else if ((e.key == 'Enter' || e.key == ' ') && !e.originalEvent.repeat) $(this).click();
        else if (e.key != 'Enter' && e.key != ' ') return;
        e.preventDefault(); // 矢印とスペースで画面を動かさない
    });
    $('.reversi_field').on('click', '.undo', function() {
        command({ func: "undo" });
    });
    // *** 戦績を消す。元に戻せないので確かめる *** //
    $('#recordModal').on('click', '.clear', function() {
        $('#recordModal').addClass('asking').find('.keep_record').focus();
    }).on('click', '.keep_record, .clear_record', function() {
        if ($(this).hasClass('clear_record')) {
            storage.removeItem('record-' + siteOptions.storage);
            showRecord();
        }
        $('#recordModal').removeClass('asking').find('.clear').focus();
    }).on('hidden.bs.modal', function() {
        $('#recordModal').removeClass('asking');
    });
    $('.reversi_field').on('click', '.reset', function() {
        if (playing()) $('#resetModal').modal('show');
        else newGame();
    });
    $('#resetModal').on('shown.bs.modal', function() {
        $(this).find('.btn-default').focus();
    }).on('hidden.bs.modal', function() {
        $('.reset').focus();
    }).on('click', '.btn-primary', newGame);
    // *** 設定画面で選んだ値を読む *** //
    function chosenSetting() {
        var setting = $.extend({}, reversiSetting);
        setting.Mode = Number($("#mMode .active input").val());
        setting.Type = Number($("#mType .active input").val());
        setting.Player = Number($("#mPlayer .active input").val());
        setting.Assist = Number($("#mAssist .active input").val());
        setting.GameSpd = Number($("#mGameSpd .active input").val());
        if (setting.GameSpd == DEF_GAME_SPD_FAST) {
            setting.PlayCpuInterVal = DEF_GAME_SPD_FAST_VAL2;
            setting.PlayDrawInterVal = DEF_GAME_SPD_FAST_VAL;
        } else if (setting.GameSpd == DEF_GAME_SPD_MID) {
            setting.PlayCpuInterVal = DEF_GAME_SPD_MID_VAL2;
            setting.PlayDrawInterVal = DEF_GAME_SPD_MID_VAL;
        } else if (setting.GameSpd == DEF_GAME_SPD_SLOW) {
            setting.PlayCpuInterVal = DEF_GAME_SPD_SLOW_VAL2;
            setting.PlayDrawInterVal = DEF_GAME_SPD_SLOW_VAL;
        }
        setting.EndAnim = Number($("#mEndAnim .active input").val());
        setting.MasuCntMenu = Number($("#mMasuCntMenu .active input").val());
        if (setting.MasuCntMenu == DEF_MASU_CNT_6) {
            setting.MasuCnt = DEF_MASU_CNT_6_VAL;
        } else if (setting.MasuCntMenu == DEF_MASU_CNT_8) {
            setting.MasuCnt = DEF_MASU_CNT_8_VAL;
        } else if (setting.MasuCntMenu == DEF_MASU_CNT_10) {
            setting.MasuCnt = DEF_MASU_CNT_10_VAL;
        } else if (setting.MasuCntMenu == DEF_MASU_CNT_12) {
            setting.MasuCnt = DEF_MASU_CNT_12_VAL;
        } else if (setting.MasuCntMenu == DEF_MASU_CNT_14) {
            setting.MasuCnt = DEF_MASU_CNT_14_VAL;
        } else if (setting.MasuCntMenu == DEF_MASU_CNT_16) {
            setting.MasuCnt = DEF_MASU_CNT_16_VAL;
        }
        setting.Theme = $("#mTheme .active input").val();
        setColors(setting, {
            PlayerColor1: $('#mPlayerColor1 input').val(),
            PlayerColor2: $('#mPlayerColor2 input').val(),
            BackGroundColor: $('#mBackGroundColor input').val(),
            BorderColor: $('#mBorderColor input').val()
        }, reversiSetting);
        return setting;
    }

    // *** 選んだ設定を保存して使う *** //
    function applySetting(setting) {
        var newPlay = playSettings(setting) !== playSettings(reversiSetting);
        reversiSetting = setting;
        storage.setItem('appSetting-' + siteOptions.storage, JSON.stringify(reversiSetting));
        $('#appMenuModal').modal('hide');
        set_theme(reversiSetting.Theme);
        if (!newPlay) {
            // *** 見た目だけの変更なら対局を続ける *** //
            redrawSquares();
            return;
        }
        appInit();
        newGame();
    }

    $('#appMenuModal').on('click', '.apply', function() {
        var setting = chosenSetting();
        if (playing() && playSettings(setting) !== playSettings(reversiSetting)) {
            // *** まだ保存しない。保存すると、再読み込みで今の対局を続けられなくなる *** //
            $('#appMenuModal').addClass('asking').find('.back').focus();
            // *** 「適用」を続けて 2 回押しても、確認に答えたことにしない *** //
            var start = $('#appMenuModal .start').prop('disabled', true);
            setTimeout(function() { start.prop('disabled', false); }, 700);
        } else {
            applySetting(setting);
        }
    });
    $('#appMenuModal').on('click', '.start', function() {
        applySetting(chosenSetting());
    });
    $('#appMenuModal').on('click', '.back', function() {
        $('#appMenuModal').removeClass('asking').find('.apply').focus();
    });
    $('#appMenuModal').on('click', '.btn-warning', function() {
        // *** デフォルト設定（適用するまで反映しない） *** //
        set_menu_ui(new ReversiSetting());
    });
    // *** ダイアログクローズイベント *** //
    $('#appMenuModal').on('hidden.bs.modal', function() {
        // *** 適用せずに閉じたら元の設定に戻す *** //
        $('#appMenuModal').removeClass('asking');
        $('.setting').focus(); // 盤ごと作り直されたあとも、キー操作の位置を保つ
        set_menu_ui(reversiSetting);
    });

    var rs_timer = false;
    $(window).resize(function() {
        if (rs_timer !== false) {
            clearTimeout(rs_timer);
        }
        rs_timer = setTimeout(function() {
            // *** 画面リサイズ処理 *** //
            set_masu_size_squer();
        }, 200);
    });
}

function cnvHexToRgb(hexVal) {
    var str = hexVal.toString();

    if (str.length < 6) {
        // #abcをa,b,cに分割
        var hex_3digit = str.match(/^#([0-9a-fA-F]{1})([0-9a-fA-F]{1})([0-9a-fA-F]{1})/);
        // aa
        var hex_r = hex_3digit[1] + hex_3digit[1];
        // bb
        var hex_g = hex_3digit[2] + hex_3digit[2];
        // cc
        var hex_b = hex_3digit[3] + hex_3digit[3];
    } else {
        // #abcdefをab,cd,efに分割
        var hex_6digit = str.match(/^#([0-9a-fA-F]{2})([0-9a-fA-F]{2})([0-9a-fA-F]{2})/);
        // ab
        var hex_r = hex_6digit[1];
        // cd
        var hex_g = hex_6digit[2];
        // ef
        var hex_b = hex_6digit[3];
    }

    // 16進数から10進数へ
    var rgb_r = parseInt(hex_r, 16);
    var rgb_g = parseInt(hex_g, 16);
    var rgb_b = parseInt(hex_b, 16);

    rgbObj = new Object();
    rgbObj.r = rgb_r;
    rgbObj.g = rgb_g;
    rgbObj.b = rgb_b;

    return rgbObj;
}

function cnvRgbToHex(r, g, b) {
    var rgb_r = r.toString(10);
    var rgb_g = g.toString(10);
    var rgb_b = b.toString(10);

    // 10進数から16進数へ
    var hex_r = (parseInt(rgb_r)).toString(16);
    var hex_g = (parseInt(rgb_g)).toString(16);
    var hex_b = (parseInt(rgb_b)).toString(16);

    // 1桁の場合は0をつける
    hex_r = hex_r.replace(/(^[0-9a-fA-F]{1}$)/, '0$1');
    hex_g = hex_g.replace(/(^[0-9a-fA-F]{1}$)/, '0$1');
    hex_b = hex_b.replace(/(^[0-9a-fA-F]{1}$)/, '0$1');

    var hex = '#' + hex_r + hex_g + hex_b;

    return hex;
}

function set_menu_ui(setting) {
    $('#appMenuModal .appMenuGrp label').each(function() {
        $(this).removeClass('active');
    });
    var ele;
    ele = $('#mMode input[value="' + Number(setting.Mode) + '"]').parent().addClass('active');
    ele = $('#mType input[value="' + Number(setting.Type) + '"]').parent().addClass('active');
    ele = $('#mPlayer input[value="' + Number(setting.Player) + '"]').parent().addClass('active');
    ele = $('#mAssist input[value="' + Number(setting.Assist) + '"]').parent().addClass('active');
    ele = $('#mGameSpd input[value="' + Number(setting.GameSpd) + '"]').parent().addClass('active');
    ele = $('#mEndAnim input[value="' + Number(setting.EndAnim) + '"]').parent().addClass('active');
    ele = $('#mMasuCntMenu input[value="' + Number(setting.MasuCntMenu) + '"]').parent().addClass('active');
    ele = $('#mTheme input[value="' + setting.Theme + '"]').parent().addClass('active');
    $('#appMenuModal .appMenuGrp .active input').prop('checked', true);
    ele = $('#mPlayerColor1 input').attr('value', setting.PlayerColor1);
    ele = $('#mPlayerColor1 input').minicolors('value', setting.PlayerColor1);
    ele = $('#mPlayerColor2 input').attr('value', setting.PlayerColor2);
    ele = $('#mPlayerColor2 input').minicolors('value', setting.PlayerColor2);
    ele = $('#mBackGroundColor input').attr('value', setting.BackGroundColor);
    ele = $('#mBackGroundColor input').minicolors('value', setting.BackGroundColor);
    ele = $('#mBorderColor input').attr('value', setting.BorderColor);
    ele = $('#mBorderColor input').minicolors('value', setting.BorderColor);
}

// *** 対局の進み方に関わる設定（テーマと色は含まない） *** //
function playSettings(s) {
    return [s.Mode, s.Type, s.Player, s.Assist, s.GameSpd, s.EndAnim, s.MasuCnt].join();
}

// *** 色を設定する。色として読めない値の代わりに fallback の色を使う *** //
function setColors(setting, colors, fallback) {
    ['PlayerColor1', 'PlayerColor2', 'BackGroundColor', 'BorderColor'].forEach(function(key) {
        var valid = /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.test(colors[key]);
        setting[key] = valid ? colors[key] : fallback[key];
    });
}

function set_theme(theme) {
    $('head link[href*="/css/theme/"]').remove();
    $('<link rel="stylesheet" media="screen">').attr('href', siteOptions.assets + 'css/theme/' + encodeURIComponent(theme) + '/bootstrap.min.css').appendTo('head');
}

function set_masu_size_squer() {
    var devHeight = $(window).height();
    var devWidth = $(window).width();
    var messageHeight = 100; // 盤の下のメッセージとボタン
    var sideMargin = 10;
    var masuSize;
    var viewSize;
    viewSize = Math.min(devHeight - messageHeight, devWidth - sideMargin);
    masuSize = (viewSize / reversiSetting.MasuCnt);
    placeMessages(devHeight - viewSize - messageHeight, (devWidth - viewSize) / 2);
    $('.reversi_field').width((Math.ceil(masuSize * reversiSetting.MasuCnt) + 1) + 'px');
    $('.reversi_field').height((Math.ceil(masuSize * reversiSetting.MasuCnt) + 1) + 'px');
    $('.reversi_field .square-wrapper').each(function() {
        $(this).css('width', masuSize + 'px');
        $(this).css('height', masuSize + 'px');
    });
    $('.reversi_field .square-wrapper .content').each(function() {
        $(this).css('line-height', (masuSize * 0.9) + 'px');
        $(this).css('font-size', Math.min(24, masuSize * 0.65) + 'px');
    });
}

// *** メッセージを盤の下か右の空きに出す。どちらも狭ければ盤に重ねる *** //
function placeMessages(below, beside) {
    var isBelow = below >= 135;
    var isBeside = !isBelow && beside >= 200;
    $('.game_msgs').toggleClass('below', isBelow).toggleClass('beside', isBeside).css({
        height: isBelow ? below : '',
        width: isBeside ? Math.min(320, beside - 16) : ''
    });
}

function appInit() {
    $('.reversi_field').empty();
    var board = $('<div class="board" role="grid" aria-label="盤。矢印キーで動き、Enter で石を置きます"><\/div>').appendTo('.reversi_field');
    for (var i = 0; i < reversiSetting.MasuCnt; i++) {
        var row = $('<div class="my_row" role="row"><\/div>');
        row.addClass('pos_row' + String(i));
        board.append(row);
        for (var j = 0; j < reversiSetting.MasuCnt; j++) {
            var ele = $('<div class="square-wrapper" role="gridcell" tabindex="-1"><div class="spacer"><div class="content"><\/div><\/div><\/div>');
            ele.addClass('pos_x' + String(j));
            ele.addClass('pos_y' + String(i));
            ele.attr('data-x', String(j));
            ele.attr('data-y', String(i));
            ele.css('border-color', reversiSetting.BorderColor);
            $('.pos_row' + String(i)).append(ele);
        }
    }
    $('.reversi_field').append('<div class="clearfix"><\/div>');
    // *** メッセージ領域配置 *** //
    $('.reversi_field').append('<div class="cur_col_msg"><\/div>');
    $('.reversi_field').append('<div class="cur_sts_msg"><\/div>');
    // *** ボタン配置 *** //
    var buttons = $('<div class="game_buttons"><\/div>').appendTo('.reversi_field');
    buttons.append('<button type="button" class="btn btn-primary btn-sm reset">リセット<\/button>');
    buttons.append('<button type="button" class="btn btn-info btn-sm setting" data-toggle="modal" data-target="#appMenuModal">設定<\/button>');
    if (can('Moves') || can('GameResult')) buttons.append('<button type="button" class="btn btn-info btn-sm record" data-toggle="modal" data-target="#recordModal">記録<\/button>');
    if (can('undo') && can('Moves')) buttons.append('<button type="button" class="btn btn-info btn-sm undo" disabled>待った<\/button>');
    showMoves('');
    drawAll();
    board.find('.square-wrapper').first().attr('tabindex', 0);
    set_masu_size_squer();
}

function drawAll() {
    $('.reversi_field .square-wrapper').each(function(index, element) {
        var curX = $(this).data('x');
        var curY = $(this).data('y');
        drawSingle(curY, curX, REVERSI_STS_NONE, 0, '');
    });
}

// *** 今の盤を、設定の色で描き直す *** //
function redrawSquares() {
    $('.reversi_field .square-wrapper').each(function() {
        $(this).css('border-color', reversiSetting.BorderColor);
        drawSingle.apply(null, $(this).data('drawn'));
    });
    showMoves($('#recordModal').data('moves'));
}

// *** メッセージを盤の上に出す。duration ミリ秒で消える。0 なら残り、閉じるボタンが付く *** //
function viewMsgDlg(title, msg, duration) {
    var ele = $('<div class="game_msg"><\/div>');
    if (title) ele.append($('<strong><\/strong>').text(title));
    ele.append($('<div><\/div>').text(msg));
    if (duration) {
        setTimeout(function() { ele.remove(); }, duration);
    } else {
        ele.addClass('keep').prepend('<button type="button" class="close" aria-label="閉じる">&times;<\/button>');
    }
    return ele.appendTo('.game_msgs');
}

function squareAt(y, x) {
    return $('.reversi_field .square-wrapper[data-x="' + x + '"][data-y="' + y + '"]');
}

// *** マスの名前。左上が a1 *** //
function squareName(y, x) {
    return String.fromCharCode(97 + Number(x)) + (Number(y) + 1);
}

// *** 直前に置かれた石に印を付ける（-1 なら印を消す） *** //
function markLastMove(y, x, undone) {
    $('.last_move').removeClass('last_move');
    var square = squareAt(y, x).addClass('last_move');
    var sts = square.length ? square.data('drawn')[2] : 0;
    var text = '';
    if (undone) text = '待ったをしました。' + (sts ? '直前の手は プレイヤー' + sts + 'の ' + squareName(y, x) + ' です' : '');
    else if (sts) text = 'プレイヤー' + sts + 'が ' + squareName(y, x) + ' に置きました';
    $('.last_move_text').text(text);
}

// *** 棋譜を出す。"1e3 2f3" は、プレイヤー1がe3、プレイヤー2がf3 *** //
function showMoves(text) {
    var moves = text ? text.split(' ') : [];
    $('#recordModal').data('moves', text);
    $('#recordModal .no_moves').toggle(!moves.length);
    $('#recordModal .moves').empty().append(moves.map(function(move) {
        var player = Number(move.charAt(0));
        if (!player) return $('<li class="unknown"><\/li>').text('ここまでの手は残っていません');
        var stone = $('<span class="stone"><\/span>').css('background-color', reversiSetting['PlayerColor' + player]);
        return $('<li><\/li>').append(stone, $('<span class="sr-only"><\/span>').text('プレイヤー' + player + ' '), move.slice(1));
    }));
}

// *** 戦績（CPUの強さごとの勝ち、負け、引き分け） *** //
var RECORD_LEVELS = ['弱い', '普通', '強い'];

function loadRecord() {
    var saved = null;
    try {
        saved = JSON.parse(storage.getItem('record-' + siteOptions.storage));
    } catch (e) {
        // 読めない戦績は 0 から数え直す
    }
    return RECORD_LEVELS.map(function(_, level) {
        var counts = saved && saved[level] || {};
        var clean = {};
        ['win', 'lose', 'draw'].forEach(function(key) {
            clean[key] = Number.isInteger(counts[key]) && counts[key] >= 0 ? counts[key] : 0;
        });
        return clean;
    });
}

// *** 結果を数える。別のタブが設定を変えることがあるので、画面の設定ではなく結果の値を使う *** //
function countResult(result) {
    var player = Number(result.Param2); // 二人対戦なら 0
    var record = loadRecord();
    var counts = record[Number(result.Param3)];
    if (!player || !counts) return;
    var winner = Number(result.Param1);
    counts[winner == REVERSI_STS_NONE ? 'draw' : winner == player ? 'win' : 'lose']++;
    try {
        storage.setItem('record-' + siteOptions.storage, JSON.stringify(record));
    } catch (e) {
        return; // 保存できなくても、結果の表示は続ける
    }
    showRecord();
}

function showResult(title, msg, result) {
    var level = Number(result.Param3);
    if (Number(result.Param2) && RECORD_LEVELS[level]) msg += '\n戦績 ' + recordText(level);
    $('.game_msg.result').remove();
    viewMsgDlg(title, msg, 0).addClass('result');
}

function recordText(level) {
    var counts = loadRecord()[level];
    return RECORD_LEVELS[level] + ': ' + counts.win + '勝 ' + counts.lose + '敗 ' + counts.draw + '分';
}

function showRecord() {
    $('#mRecord ul').empty().append(RECORD_LEVELS.map(function(_, level) {
        return $('<li><\/li>').text(recordText(level));
    }));
}

function drawSingle(y, x, sts, bk, text) {
    var tgtEle = squareAt(y, x);
    var tgtEle2 = tgtEle.find('.content');
    tgtEle.data('drawn', [y, x, sts, bk, text]);
    var state = Number(sts) ? 'プレイヤー' + sts + 'の石' : Number(bk) ? '置けます' : '空き';
    tgtEle.attr('aria-label', squareName(y, x) + ' ' + state);
    // *** 石の状態変更 *** //
    if (sts == REVERSI_STS_NONE) {
        tgtEle2.removeClass('stone_white');
        tgtEle2.removeClass('stone_black');
        tgtEle2.css('background-color', 'transparent');
    } else if (sts == REVERSI_STS_BLACK) {
        tgtEle2.removeClass('stone_white');
        tgtEle2.addClass('stone_black');
        tgtEle2.css('background-color', reversiSetting.PlayerColor1);
    } else if (sts == REVERSI_STS_WHITE) {
        tgtEle2.addClass('stone_white');
        tgtEle2.removeClass('stone_black');
        tgtEle2.css('background-color', reversiSetting.PlayerColor2);
    }
    // *** マスの状態変更 *** //
    var bkCol = reversiSetting.BackGroundColor;
    if (bk == 1) {
        tgtEle.removeClass('cell_back_green');
        tgtEle.removeClass('cell_back_magenta');
        tgtEle.removeClass('cell_back_red');
        tgtEle.addClass('cell_back_blue');
        // *** 色変換 *** //
        var cnvCol = cnvHexToRgb(bkCol);
        cnvCol.g -= 127;
        if (cnvCol.g < 0) cnvCol.g += 255;
        cnvCol.b += 255;
        if (255 < cnvCol.b) cnvCol.b -= 255;
        bkCol = cnvRgbToHex(cnvCol.r, cnvCol.g, cnvCol.b);
    } else if (bk == 2) {
        tgtEle.removeClass('cell_back_green');
        tgtEle.removeClass('cell_back_magenta');
        tgtEle.addClass('cell_back_red');
        tgtEle.removeClass('cell_back_blue');
        // *** 色変換 *** //
        var cnvCol = cnvHexToRgb(bkCol);
        cnvCol.r += 255;
        if (255 < cnvCol.r) cnvCol.r -= 255;
        cnvCol.g -= 127;
        if (cnvCol.g < 0) cnvCol.g += 255;
        cnvCol.b -= 127;
        if (cnvCol.b < 0) cnvCol.b += 255;
        bkCol = cnvRgbToHex(cnvCol.r, cnvCol.g, cnvCol.b);
    } else if (bk == 3) {
        tgtEle.removeClass('cell_back_green');
        tgtEle.addClass('cell_back_magenta');
        tgtEle.removeClass('cell_back_red');
        tgtEle.removeClass('cell_back_blue');
        // *** 色変換 *** //
        var cnvCol = cnvHexToRgb(bkCol);
        cnvCol.r += 255;
        if (255 < cnvCol.r) cnvCol.r -= 255;
        cnvCol.b += 255;
        if (255 < cnvCol.b) cnvCol.b -= 255;
        bkCol = cnvRgbToHex(cnvCol.r, cnvCol.g, cnvCol.b);
    } else {
        tgtEle.addClass('cell_back_green');
        tgtEle.removeClass('cell_back_magenta');
        tgtEle.removeClass('cell_back_red');
        tgtEle.removeClass('cell_back_blue');
    }
    tgtEle.css('background-color', bkCol);
    // *** テキストの状態変更 *** //
    if (text == '0' || text == 0) {
        text = "";
    }
    tgtEle2.text(text);
}

function curColMsg(text) {
    $('.cur_col_msg').text(text);
}

function curStsMsg(text) {
    $('.cur_sts_msg').text(text);
}